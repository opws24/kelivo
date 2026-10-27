import 'dart:convert';

import '../models/tavern_card.dart';

/// Assembles one card into a self-contained HTML document.
///
/// The state snapshot is injected before any library or card script so
/// TavernHelper's synchronous reads work during card initialization.
class TavernHtmlBuilder {
  const TavernHtmlBuilder._();

  /// Load order matters: toastr depends on jQuery, and the shim expects the
  /// helper libraries to already exist when a card calls them.
  static const List<String> libraryOrder = <String>[
    'jquery.min.js',
    'lodash.min.js',
    'zod.umd.js',
    'vue.global.prod.js',
    'showdown.min.js',
    'toastr.min.js',
    'js-yaml.min.js',
    'sortable.min.js',
  ];

  static const String _hostCss = '''
html, body { margin: 0; padding: 0; }
body { overflow: auto; -webkit-tap-highlight-color: transparent; }
img, video { max-width: 100%; }
.kelivo-tavern-error {
  color: #b91c1c; font: 13px/1.4 sans-serif; padding: 12px; white-space: pre-wrap;
}
''';

  /// Reports the rendered card height back to Dart.
  ///
  /// Cards written for JS-Slash-Runner often post `{height: ...}` to
  /// `window.parent`; when this page is the top-level document those messages
  /// loop back here, so both paths feed the same channel.
  static const String heightScript = r'''
(function () {
  var last = -1;
  var pending = 0;
  function emit(height) {
    if (!isFinite(height) || height <= 0) return;
    height = Math.ceil(height);
    if (Math.abs(height - last) < 1) return;
    last = height;
    try {
      if (window.TavernHeight && window.TavernHeight.postMessage) {
        window.TavernHeight.postMessage(String(height));
      }
    } catch (error) {}
  }
  function measure() {
    var body = document.body;
    var root = document.documentElement;
    // Prefer the body's content height. The root scrollHeight is the WebView
    // viewport, so including it would pin a short card to its initial height.
    var height = 0;
    if (body) {
      height = Math.max(
        body.scrollHeight,
        body.offsetHeight,
        Math.ceil(body.getBoundingClientRect().height)
      );
    }
    if (!height && root) {
      height = Math.max(root.scrollHeight, root.offsetHeight);
    }
    emit(height);
  }
  function schedule() {
    if (pending) return;
    pending = requestAnimationFrame(function () {
      pending = 0;
      measure();
    });
  }
  function observe() {
    measure();
    if (typeof ResizeObserver === 'function') {
      try {
        var observer = new ResizeObserver(schedule);
        if (document.body) observer.observe(document.body);
        observer.observe(document.documentElement);
      } catch (error) {}
    }
    window.addEventListener('resize', schedule);
    window.addEventListener('message', function (event) {
      var data = event.data;
      if (data && typeof data === 'object' && typeof data.height === 'number') {
        emit(data.height);
      }
    });
  }
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', observe);
  } else {
    observe();
  }
  setTimeout(schedule, 80);
  setTimeout(schedule, 400);
  setTimeout(schedule, 1200);
})();
''';

  /// Picks only the libraries the card actually references.
  ///
  /// Inlining every bundled library added ~600 KB of script parsing to every
  /// card load; most cards use none of it.
  static Set<String> detectLibraries(String html) {
    final result = <String>{};
    final lower = html.toLowerCase();
    if (lower.contains('jquery') || RegExp(r'\$\s*\(').hasMatch(html)) {
      result.add('jquery.min.js');
    }
    if (RegExp(r'_\s*[.(]').hasMatch(html)) {
      result.add('lodash.min.js');
    }
    if (RegExp(r'\bVue\s*[.(]|\bcreateApp\s*\(').hasMatch(html)) {
      result.add('vue.global.prod.js');
    }
    if (RegExp(r'\bzod\b|\bz\s*\.').hasMatch(html)) {
      result.add('zod.umd.js');
    }
    if (lower.contains('showdown')) {
      result.add('showdown.min.js');
    }
    if (lower.contains('toastr')) {
      result.add('toastr.min.js');
    }
    if (RegExp(r'\bYAML\s*\.').hasMatch(html)) {
      result.add('js-yaml.min.js');
    }
    if (lower.contains('sortable')) {
      result.add('sortable.min.js');
    }
    return result;
  }

  static String build({
    required TavernCard card,
    required Map<String, dynamic> state,
    required String shim,
    required Map<String, String> libraries,
    Map<String, String> styles = const <String, String>{},
    Iterable<String>? libraryNames,
  }) {
    final injection = StringBuffer()
      ..writeln('<meta charset="utf-8">')
      ..writeln(
        '<meta name="viewport" content="width=device-width,initial-scale=1">',
      )
      ..writeln('<style>$_hostCss</style>')
      ..writeln(
        '<script>window.__TH_STATE__ = ${_jsonForScript(state)};</script>',
      );
    for (final css in styles.values) {
      if (css.isEmpty) continue;
      injection.writeln('<style>$css</style>');
    }
    final names = libraryNames?.toSet();
    for (final name in libraryOrder) {
      if (names != null && !names.contains(name)) continue;
      final source = libraries[name];
      if (source == null || source.isEmpty) continue;
      injection
        ..writeln('<script data-kelivo-lib="$name">')
        ..writeln(source)
        ..writeln('</script>');
    }
    injection
      ..writeln('<script data-kelivo-shim="true">')
      ..writeln(shim)
      ..writeln('</script>')
      ..writeln('<script data-kelivo-height="true">')
      ..writeln(heightScript)
      ..writeln('</script>');

    return _injectIntoDocument(card.html, injection.toString());
  }

  /// JSON is embedded in an inline script, so a literal `</script>` inside a
  /// message must not be able to close the tag early.
  static String _jsonForScript(Object? value) => jsonEncode(value)
      .replaceAll('<', r'\u003c')
      .replaceAll(' ', r'\u2028')
      .replaceAll(' ', r'\u2029');

  static String _injectIntoDocument(String html, String injection) {
    final head = RegExp(
      r'<head\b[^>]*>',
      caseSensitive: false,
    ).firstMatch(html);
    if (head != null) {
      return html.replaceRange(head.end, head.end, injection);
    }
    final htmlTag = RegExp(
      r'<html\b[^>]*>',
      caseSensitive: false,
    ).firstMatch(html);
    if (htmlTag != null) {
      return html.replaceRange(
        htmlTag.end,
        htmlTag.end,
        '<head>$injection</head>',
      );
    }
    return '<!DOCTYPE html><html><head>$injection</head><body>$html</body></html>';
  }
}
