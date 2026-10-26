/// Snapshot of the panel's card-detection inputs, shown in the settings page.
///
/// The panel hides itself when no card is found, so this is the only place a
/// user can tell *why* a chat has no frontend: the switch, the bound preset,
/// the preset's regex scripts, and the latest reply are reported separately.
class TavernDiagnostics {
  const TavernDiagnostics({
    this.enabled = false,
    this.supported = true,
    this.conversationId,
    this.conversationTitle = '',
    this.messageCount = 0,
    this.presetId,
    this.presetName,
    this.presetRawPresent = false,
    this.presetRuleCount = 0,
    this.visualRuleCount = 0,
    this.cardCount = 0,
    this.hasLatestAssistant = false,
    this.latestHasSuot = false,
    this.latestHasHtmlCard = false,
    this.refreshedAt,
    this.lastError,
  });

  final bool enabled;
  final bool supported;
  final String? conversationId;
  final String conversationTitle;
  final int messageCount;
  final String? presetId;
  final String? presetName;

  /// Whether the stored preset still carries the original SillyTavern JSON.
  /// Regex extensions live there; a preset without it cannot produce cards.
  final bool presetRawPresent;

  /// Enabled regex rules read from the preset.
  final int presetRuleCount;

  /// Enabled preset rules that can transform an assistant message for display.
  final int visualRuleCount;

  final int cardCount;
  final bool hasLatestAssistant;
  final bool latestHasSuot;
  final bool latestHasHtmlCard;
  final DateTime? refreshedAt;
  final String? lastError;

  TavernDiagnostics copyWith({
    bool? enabled,
    bool? supported,
    String? conversationId,
    String? conversationTitle,
    int? messageCount,
    String? presetId,
    String? presetName,
    bool? presetRawPresent,
    int? presetRuleCount,
    int? visualRuleCount,
    int? cardCount,
    bool? hasLatestAssistant,
    bool? latestHasSuot,
    bool? latestHasHtmlCard,
    DateTime? refreshedAt,
    String? lastError,
  }) {
    return TavernDiagnostics(
      enabled: enabled ?? this.enabled,
      supported: supported ?? this.supported,
      conversationId: conversationId ?? this.conversationId,
      conversationTitle: conversationTitle ?? this.conversationTitle,
      messageCount: messageCount ?? this.messageCount,
      presetId: presetId ?? this.presetId,
      presetName: presetName ?? this.presetName,
      presetRawPresent: presetRawPresent ?? this.presetRawPresent,
      presetRuleCount: presetRuleCount ?? this.presetRuleCount,
      visualRuleCount: visualRuleCount ?? this.visualRuleCount,
      cardCount: cardCount ?? this.cardCount,
      hasLatestAssistant: hasLatestAssistant ?? this.hasLatestAssistant,
      latestHasSuot: latestHasSuot ?? this.latestHasSuot,
      latestHasHtmlCard: latestHasHtmlCard ?? this.latestHasHtmlCard,
      refreshedAt: refreshedAt ?? this.refreshedAt,
      lastError: lastError ?? this.lastError,
    );
  }
}
