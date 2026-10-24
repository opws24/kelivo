import 'package:flutter_test/flutter_test.dart';

import 'package:Kelivo/core/models/assistant.dart';

void main() {
  test('round-trips the preset binding and clears it explicitly', () {
    const assistant = Assistant(id: 'a1', name: 'A', presetId: 'preset-1');

    final decoded = Assistant.fromJson(assistant.toJson());

    expect(decoded.presetId, 'preset-1');
    expect(decoded.copyWith(name: 'B').presetId, 'preset-1');
    expect(decoded.copyWith(clearPresetId: true).presetId, isNull);
  });
}
