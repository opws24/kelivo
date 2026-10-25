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

  static String build({
    required TavernCard card,
    required Map<String, dynamic> state,
    required String shim,
    required Map<String, String> libraries,
    Map<String, String> styles = const <String, String>{},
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
    for (final name in libraryOrder) {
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
