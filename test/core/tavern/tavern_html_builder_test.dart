import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/tavern/models/tavern_card.dart';
import 'package:Kelivo/core/tavern/services/tavern_html_builder.dart';

void main() {
  const card = TavernCard(
    messageId: 'm1',
    floorIndex: 0,
    html:
        '<!DOCTYPE html><html><head><title>Status</title></head>'
        '<body><div id="app"></div></body></html>',
    title: 'Status',
    blockIndex: 0,
    language: 'html',
  );

  test('injects state, libraries and shim before card scripts', () {
    final html = TavernHtmlBuilder.build(
      card: card,
      state: const {
        'userName': 'Bob',
        'variables': {
          'message': {'hp': 10},
        },
      },
      shim: 'window.__shimLoaded = true;',
      libraries: const {
        'jquery.min.js': 'window.jQuery = {};',
        'vue.global.prod.js': 'window.Vue = {};',
      },
    );

    final stateIndex = html.indexOf('window.__TH_STATE__');
    final jqueryIndex = html.indexOf('data-kelivo-lib="jquery.min.js"');
    final vueIndex = html.indexOf('data-kelivo-lib="vue.global.prod.js"');
    final shimIndex = html.indexOf('window.__shimLoaded');
    final titleIndex = html.indexOf('<title>Status</title>');

    expect(stateIndex, greaterThan(html.indexOf('<head>')));
    expect(jqueryIndex, greaterThan(stateIndex));
    expect(vueIndex, greaterThan(jqueryIndex));
    expect(shimIndex, greaterThan(vueIndex));
    expect(titleIndex, greaterThan(shimIndex));
  });

  test('escapes script-closing sequences inside the state JSON', () {
    final html = TavernHtmlBuilder.build(
      card: card,
      state: const {'message': '</script><script>alert(1)</script>'},
      shim: '',
      libraries: const {},
    );

    expect(html, contains(r'\u003c/script'));
    expect(html, isNot(contains('"</script><script>alert(1)')));
  });

  test('only injects libraries the card names', () {
    final html = TavernHtmlBuilder.build(
      card: card,
      state: const {},
      shim: 'window.shim = true;',
      libraries: const {
        'jquery.min.js': 'window.jQuery = {};',
        'vue.global.prod.js': 'window.Vue = {};',
      },
      libraryNames: const ['vue.global.prod.js'],
    );
    expect(html, isNot(contains('data-kelivo-lib="jquery.min.js"')));
    expect(html, contains('data-kelivo-lib="vue.global.prod.js"'));
    expect(html, contains('data-kelivo-height="true"'));
  });

  test('detectLibraries finds jquery, lodash, vue and zod', () {
    expect(
      TavernHtmlBuilder.detectLibraries(
        r'''<body><script>$(function(){ _.set("a", 1); Vue.createApp({}); z.object({}); })</script></body>''',
      ),
      containsAll(<String>[
        'jquery.min.js',
        'lodash.min.js',
        'vue.global.prod.js',
        'zod.umd.js',
      ]),
    );
    expect(
      TavernHtmlBuilder.detectLibraries(
        '<body><div>plain html card</div></body>',
      ),
      isEmpty,
    );
  });

  test('wraps a fragment without a head', () {
    final html = TavernHtmlBuilder.build(
      card: const TavernCard(
        messageId: 'm2',
        floorIndex: 1,
        html: '<html><body><p>hi</p></body></html>',
        title: 'x',
        blockIndex: 0,
        language: 'html',
      ),
      state: const {'userName': 'Bob'},
      shim: '',
      libraries: const {},
    );
    expect(html, contains('<head>'));
    expect(html, contains('window.__TH_STATE__'));
    expect(html, contains('<p>hi</p>'));
  });
}
