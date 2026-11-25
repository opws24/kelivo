import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/tavern/models/tavern_route_check.dart';

void main() {
  test('route check survives a JSON round trip', () {
    final check = TavernRouteCheck(
      time: DateTime(2026, 11, 25, 21, 30),
      conversationTitle: '咒术回战',
      expectedModel: 'pg-gemini-4-hydrogen-low',
      servedModel: 'gemini-3-flash',
      verdict: TavernRouteVerdict.mismatch,
      note: '',
      applied: const ['授权头', '抗截断'],
    );

    final restored = TavernRouteCheck.fromJson(check.toJson());
    expect(restored, isNotNull);
    expect(restored!.time, check.time);
    expect(restored.conversationTitle, '咒术回战');
    expect(restored.expectedModel, 'pg-gemini-4-hydrogen-low');
    expect(restored.servedModel, 'gemini-3-flash');
    expect(restored.verdict, TavernRouteVerdict.mismatch);
    expect(restored.applied, ['授权头', '抗截断']);
  });

  test('malformed records are dropped instead of breaking the report', () {
    expect(TavernRouteCheck.fromJson(const {}), isNull);
    expect(
      TavernRouteCheck.fromJson(const {
        'time': '2026-11-25T21:30:00.000',
        'verdict': 'nonsense',
      }),
      isNull,
    );
  });

  test('an unverified record keeps its reason', () {
    final restored = TavernRouteCheck.fromJson({
      'time': DateTime(2026, 11, 25).toIso8601String(),
      'verdict': 'unverified',
      'note': 'scope_out',
    });
    expect(restored!.verdict, TavernRouteVerdict.unverified);
    expect(restored.note, 'scope_out');
    expect(restored.applied, isEmpty);
  });
}
