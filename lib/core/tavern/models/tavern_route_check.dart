/// One anti-route verification result, stored so the UI can show it without
/// the user having to read raw request logs.
enum TavernRouteVerdict { match, mismatch, unverified }

class TavernRouteCheck {
  const TavernRouteCheck({
    required this.time,
    required this.conversationTitle,
    required this.expectedModel,
    required this.servedModel,
    required this.verdict,
    this.note = '',
    this.applied = const <String>[],
  });

  final DateTime time;
  final String conversationTitle;
  final String expectedModel;
  final String servedModel;
  final TavernRouteVerdict verdict;

  /// Machine hint for [TavernRouteVerdict.unverified]: `verify_off`,
  /// `scope_out` or `no_model`.
  final String note;

  /// Layers the protection plan injected this turn.
  final List<String> applied;

  Map<String, dynamic> toJson() => {
    'time': time.toIso8601String(),
    'title': conversationTitle,
    'expected': expectedModel,
    'served': servedModel,
    'verdict': verdict.name,
    'note': note,
    'applied': applied,
  };

  static TavernRouteCheck? fromJson(Map<String, dynamic> json) {
    final time = DateTime.tryParse('${json['time'] ?? ''}');
    if (time == null) return null;
    TavernRouteVerdict? verdict;
    for (final value in TavernRouteVerdict.values) {
      if (value.name == json['verdict']) verdict = value;
    }
    if (verdict == null) return null;
    return TavernRouteCheck(
      time: time,
      conversationTitle: '${json['title'] ?? ''}',
      expectedModel: '${json['expected'] ?? ''}',
      servedModel: '${json['served'] ?? ''}',
      verdict: verdict,
      note: '${json['note'] ?? ''}',
      applied: [
        for (final item in (json['applied'] as List?) ?? const <Object?>[])
          if ('$item'.isNotEmpty) '$item',
      ],
    );
  }
}
