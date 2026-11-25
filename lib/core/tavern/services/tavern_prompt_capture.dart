import 'dart:convert';

/// One message as it was actually sent to the provider.
class TavernPromptMessage {
  const TavernPromptMessage({required this.role, required this.text});

  final String role;
  final String text;

  int get charCount => text.length;
}

/// Snapshot of one outgoing request, captured after every pass has run.
///
/// This is the exact payload minus transport details: what the model reads,
/// including the protection layer's injections. Kept in memory only — it is a
/// debugging surface, not a transcript.
class TavernPromptSnapshot {
  const TavernPromptSnapshot({
    required this.time,
    required this.conversationId,
    required this.assistantName,
    required this.modelId,
    required this.providerLabel,
    this.maxTokens,
    this.applied = const <String>[],
    required this.messages,
  });

  final DateTime time;
  final String conversationId;
  final String assistantName;
  final String modelId;
  final String providerLabel;
  final int? maxTokens;

  /// Protection layers applied to this request.
  final List<String> applied;
  final List<TavernPromptMessage> messages;

  int get totalChars =>
      messages.fold(0, (sum, message) => sum + message.charCount);

  List<TavernPromptMessage> get systemMessages =>
      messages.where((message) => message.role == 'system').toList();

  /// Flattens one API message's content into plain text for display.
  static String textOf(Object? content) {
    if (content == null) return '';
    if (content is String) return content;
    if (content is List) {
      final parts = <String>[];
      for (final item in content) {
        if (item is Map) {
          final text = item['text'];
          if (text is String && text.isNotEmpty) {
            parts.add(text);
            continue;
          }
          final type = item['type'];
          if (type == 'image_url' || type == 'image') {
            parts.add('[图片]');
          } else if (type == 'file' || type == 'document') {
            parts.add('[文件]');
          } else if (type != null) {
            parts.add('[$type]');
          }
        } else {
          parts.add('$item');
        }
      }
      return parts.join('\n');
    }
    try {
      return jsonEncode(content);
    } catch (_) {
      return '$content';
    }
  }
}

/// Process-wide ring of the last few outgoing requests.
class TavernPromptCapture {
  TavernPromptCapture._();

  static final TavernPromptCapture instance = TavernPromptCapture._();

  static const int limit = 5;

  final List<TavernPromptSnapshot> _snapshots = <TavernPromptSnapshot>[];

  List<TavernPromptSnapshot> get snapshots =>
      List<TavernPromptSnapshot>.unmodifiable(_snapshots);

  TavernPromptSnapshot? get latest =>
      _snapshots.isEmpty ? null : _snapshots.first;

  void add(TavernPromptSnapshot snapshot) {
    _snapshots.insert(0, snapshot);
    if (_snapshots.length > limit) {
      _snapshots.removeRange(limit, _snapshots.length);
    }
  }

  void clear() => _snapshots.clear();

  /// Plain-text export of one snapshot, for sharing or comparing.
  String exportText(TavernPromptSnapshot snapshot) {
    final buffer = StringBuffer()
      ..writeln('时间：${snapshot.time.toLocal()}')
      ..writeln('助手：${snapshot.assistantName}')
      ..writeln('模型：${snapshot.modelId}')
      ..writeln('渠道：${snapshot.providerLabel}')
      ..writeln('max_tokens：${snapshot.maxTokens ?? '-'}')
      ..writeln('注入：${snapshot.applied.join(' / ')}');
    for (var i = 0; i < snapshot.messages.length; i++) {
      final message = snapshot.messages[i];
      buffer
        ..writeln()
        ..writeln('===== #$i ${message.role} =====')
        ..writeln(message.text);
    }
    return buffer.toString();
  }
}
