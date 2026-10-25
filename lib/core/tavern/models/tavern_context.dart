/// Identity needed to resolve every Tavern variable scope.
class TavernContext {
  const TavernContext({
    required this.conversationId,
    this.assistantId = '',
    this.presetId,
    this.messageId,
  });

  final String conversationId;
  final String assistantId;
  final String? presetId;

  /// Selected floor's message id when a scope-sensitive operation needs it.
  final String? messageId;

  TavernContext copyWith({
    String? conversationId,
    String? assistantId,
    String? presetId,
    String? messageId,
  }) {
    return TavernContext(
      conversationId: conversationId ?? this.conversationId,
      assistantId: assistantId ?? this.assistantId,
      presetId: presetId ?? this.presetId,
      messageId: messageId ?? this.messageId,
    );
  }
}
