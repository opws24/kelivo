import '../../database/extension_entity_store.dart';
import '../../models/chat_message.dart';
import '../../services/chat/chat_service.dart';
import '../models/tavern_context.dart';
import '../models/tavern_variable_scope.dart';
import 'tavern_variable_snapshot.dart';

/// Persistent TavernHelper variable storage.
///
/// - global / character / preset: `extension_entity_rows` kind `tavern_var`
/// - chat: `Conversation.extras['tavern.variables']`
/// - message: `ChatMessage.extras['tavern.variables']`
///
/// No schema migration is involved; all payloads are JSON.
class TavernVariableStore {
  TavernVariableStore({required this.entities, required this.chatService});

  static const String chatExtrasKey = 'tavern.variables';
  static const String _globalId = 'global';
  static const String _characterPrefix = 'character:';
  static const String _presetPrefix = 'preset:';

  final ExtensionEntityStore entities;
  final ChatService chatService;

  /// Loads every scope once for synchronous prompt rendering.
  Future<TavernVariableSnapshot> snapshot(TavernContext context) async {
    final global = await read(TavernVariableScope.global, context);
    final character = await read(TavernVariableScope.character, context);
    final preset = await read(TavernVariableScope.preset, context);
    final chat = await read(TavernVariableScope.chat, context);
    final message = readLatestMessage(context.conversationId);
    return TavernVariableSnapshot(
      global: global,
      character: character,
      preset: preset,
      chat: chat,
      message: message,
    );
  }

  Future<Map<String, dynamic>> read(
    TavernVariableScope scope,
    TavernContext context, {
    String? messageId,
  }) async {
    switch (scope) {
      case TavernVariableScope.global:
        return _readEntity(_globalId);
      case TavernVariableScope.character:
        if (context.assistantId.isEmpty) return const <String, dynamic>{};
        return _readEntity('$_characterPrefix${context.assistantId}');
      case TavernVariableScope.preset:
        final presetId = context.presetId;
        if (presetId == null || presetId.isEmpty) {
          return const <String, dynamic>{};
        }
        return _readEntity('$_presetPrefix$presetId');
      case TavernVariableScope.chat:
        return _readChat(context.conversationId);
      case TavernVariableScope.message:
        return readMessage(
          context.conversationId,
          messageId ?? context.messageId,
        );
    }
  }

  Future<void> replace(
    TavernVariableScope scope,
    TavernContext context,
    Map<String, dynamic> value,
  ) async {
    switch (scope) {
      case TavernVariableScope.global:
        await _writeEntity(_globalId, value);
        return;
      case TavernVariableScope.character:
        if (context.assistantId.isEmpty) return;
        await _writeEntity('$_characterPrefix${context.assistantId}', value);
        return;
      case TavernVariableScope.preset:
        final presetId = context.presetId;
        if (presetId == null || presetId.isEmpty) return;
        await _writeEntity('$_presetPrefix$presetId', value);
        return;
      case TavernVariableScope.chat:
        await _writeChat(context.conversationId, value);
        return;
      case TavernVariableScope.message:
        final messageId = context.messageId;
        if (messageId == null || messageId.isEmpty) return;
        await _writeMessage(context.conversationId, messageId, value);
        return;
    }
  }

  Future<Map<String, dynamic>> update(
    TavernVariableScope scope,
    TavernContext context,
    Map<String, dynamic> Function(Map<String, dynamic> current) updater, {
    String? messageId,
  }) async {
    final current = await read(scope, context, messageId: messageId);
    final next = updater(Map<String, dynamic>.from(current));
    await replace(
      scope,
      messageId == null ? context : context.copyWith(messageId: messageId),
      next,
    );
    return next;
  }

  /// Variables of [messageId], falling back to the closest earlier selected
  /// floor that still carries variables (MVU state carries forward).
  Map<String, dynamic> readMessage(String conversationId, String? messageId) {
    final selected = selectedMessages(conversationId);
    if (selected.isEmpty) return const <String, dynamic>{};

    var start = selected.length - 1;
    if (messageId != null) {
      final index = selected.indexWhere((message) => message.id == messageId);
      if (index >= 0) start = index;
    }
    for (var index = start; index >= 0; index--) {
      final variables = _messageVariables(selected[index]);
      if (variables.isNotEmpty) return variables;
    }
    return const <String, dynamic>{};
  }

  Map<String, dynamic> readLatestMessage(String conversationId) {
    final selected = selectedMessages(conversationId);
    for (var index = selected.length - 1; index >= 0; index--) {
      final variables = _messageVariables(selected[index]);
      if (variables.isNotEmpty) return variables;
    }
    return const <String, dynamic>{};
  }

  /// Selected version of each floor, in conversation order.
  List<ChatMessage> selectedMessages(String conversationId) {
    final all = chatService.getMessages(conversationId);
    if (all.isEmpty) return const <ChatMessage>[];
    final conversation = chatService.getConversation(conversationId);
    final selections = conversation?.versionSelections ?? const <String, int>{};
    final byGroup = <String, List<ChatMessage>>{};
    final order = <String>[];
    for (final message in all) {
      final groupId = message.groupId ?? message.id;
      if (!byGroup.containsKey(groupId)) order.add(groupId);
      byGroup.putIfAbsent(groupId, () => <ChatMessage>[]).add(message);
    }
    final selected = <ChatMessage>[];
    for (final groupId in order) {
      final versions = byGroup[groupId]!;
      final wanted = selections[groupId];
      ChatMessage? chosen;
      if (wanted != null) {
        for (final version in versions) {
          if (version.version == wanted) {
            chosen = version;
            break;
          }
        }
      }
      chosen ??= versions.reduce((a, b) => a.version >= b.version ? a : b);
      selected.add(chosen);
    }
    return selected;
  }

  Map<String, dynamic> _messageVariables(ChatMessage message) {
    final raw = message.extras[chatExtrasKey];
    if (raw is Map) return raw.cast<String, dynamic>();
    return const <String, dynamic>{};
  }

  Map<String, dynamic> _readChat(String conversationId) {
    final conversation = chatService.getConversation(conversationId);
    final raw = conversation?.extras[chatExtrasKey];
    if (raw is Map) return raw.cast<String, dynamic>();
    return const <String, dynamic>{};
  }

  Future<void> _writeChat(
    String conversationId,
    Map<String, dynamic> value,
  ) async {
    await chatService.updateConversationExtras(conversationId, (extras) {
      return <String, dynamic>{...extras, chatExtrasKey: value};
    });
  }

  Future<void> _writeMessage(
    String conversationId,
    String messageId,
    Map<String, dynamic> value,
  ) async {
    final all = chatService.getMessages(conversationId);
    ChatMessage? message;
    for (final candidate in all) {
      if (candidate.id == messageId) {
        message = candidate;
        break;
      }
    }
    final extras = <String, dynamic>{...?message?.extras, chatExtrasKey: value};
    await chatService.updateMessageExtras(conversationId, messageId, extras);
  }

  Future<Map<String, dynamic>> _readEntity(String id) async {
    final entity = await entities.get(
      ExtensionEntityStore.kindTavernVariable,
      id,
    );
    if (entity == null) return const <String, dynamic>{};
    final raw = entity.payload['variables'];
    if (raw is Map) return raw.cast<String, dynamic>();
    return entity.payload;
  }

  Future<void> _writeEntity(String id, Map<String, dynamic> value) {
    return entities.upsert(
      ExtensionEntityStore.kindTavernVariable,
      id,
      <String, dynamic>{'variables': value},
    );
  }
}
