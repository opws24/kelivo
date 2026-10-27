import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../models/chat_message.dart';
import '../models/tavern_context.dart';
import '../models/tavern_variable_scope.dart';
import 'tavern_mvu_parser.dart';
import 'tavern_variable_path.dart';
import 'tavern_variable_store.dart';

/// Minimal MVU-compatible state machine.
///
/// It deliberately does not execute MagVarUpdate's bundle: P1 supports the
/// `[InitVar]` / `<initvar>` initializers and the `_.set/insert/delete/add/move`
/// commands that status-bar cards depend on. Schema coercion, extra-model
/// analysis and tool calling stay out of scope.
class TavernMvuService {
  TavernMvuService({required this.store});

  static const String _initVarPattern = r'<initvar>([\s\S]*?)</initvar>';
  static const String sourceHashKey = r'$mvu_source_hash';

  final TavernVariableStore store;

  /// Ensures the first floor carries `stat_data`. [initVarSources] are the
  /// contents of active worldbook entries whose name/comment contains
  /// `[InitVar]`, in worldbook order.
  Future<Map<String, dynamic>> ensureInitialized(
    TavernContext context, {
    List<String> initVarSources = const <String>[],
  }) async {
    final existing = store.readLatestMessage(context.conversationId);
    final existingStat = existing['stat_data'];
    if (existingStat is Map && existingStat.isNotEmpty) return existing;

    final selected = store.selectedMessages(context.conversationId);
    if (selected.isEmpty) return const <String, dynamic>{};

    var statData = <String, dynamic>{};
    for (final source in initVarSources) {
      final parsed = TavernMvuParser.parseInitVar(source);
      if (parsed.isEmpty) continue;
      statData = deepMergeVariables(statData, parsed);
    }

    final first = selected.first;
    final initVarBlock = RegExp(
      _initVarPattern,
      caseSensitive: false,
    ).firstMatch(first.content);
    if (initVarBlock != null) {
      final parsed = TavernMvuParser.parseInitVar(initVarBlock.group(1)!);
      if (parsed.isNotEmpty) statData = deepMergeVariables(statData, parsed);
    }
    // Plain chats carry no MVU state; leave their message extras untouched.
    if (statData.isEmpty) return const <String, dynamic>{};

    final variables = <String, dynamic>{
      'stat_data': statData,
      'display_data': _deepCopy(statData),
      'initialized_lorebooks': <String, dynamic>{},
    };
    await store.replace(
      TavernVariableScope.message,
      context.copyWith(messageId: first.id),
      variables,
    );
    return variables;
  }

  /// Applies this message's MVU commands on top of the previous selected floor
  /// and persists the result into the message's extras.
  Future<Map<String, dynamic>> applyToMessage(
    TavernContext context,
    ChatMessage message,
  ) async {
    if (!TavernMvuParser.mayContainUpdates(message.content)) {
      return _messageVariables(message);
    }
    final selected = store.selectedMessages(context.conversationId);
    final groupId = message.groupId ?? message.id;
    final groupIndex = selected.indexWhere(
      (candidate) => (candidate.groupId ?? candidate.id) == groupId,
    );
    String? previousId;
    if (groupIndex > 0) {
      previousId = selected[groupIndex - 1].id;
    } else if (groupIndex < 0 && selected.isNotEmpty) {
      previousId = selected.last.id;
    }

    final base = store.readMessage(
      context.conversationId,
      previousId ?? message.id,
    );
    final hash = sha1.convert(utf8.encode(message.content)).toString();
    final own = _messageVariables(message);
    if (own[sourceHashKey] == hash &&
        own['stat_data'] is Map &&
        message.content.trim().isNotEmpty) {
      return own;
    }

    final result = TavernMvuParser.apply(message.content, base);
    final variables = result.variables;
    final statData = variables['stat_data'];
    if (statData is Map && statData.isNotEmpty) {
      variables['stat_data'] = statData;
      // P1 has no extra-model analysis; mirror stat_data so cards that read
      // display_data never show the pre-update snapshot.
      variables['display_data'] = _deepCopy(statData);
    }
    variables['initialized_lorebooks'] ??= <String, dynamic>{};

    // No commands means nothing to persist: `readMessage` already carries the
    // previous floor's state forward, so writing a copy to every reply would
    // only bloat `extras_json` and make later `[InitVar]` setup look complete.
    if (message.content.trim().isEmpty || result.commands.isEmpty) {
      return variables;
    }

    variables[sourceHashKey] = hash;
    await store.replace(
      TavernVariableScope.message,
      context.copyWith(messageId: message.id),
      variables,
    );
    return variables;
  }

  Map<String, dynamic> _messageVariables(ChatMessage message) {
    final raw = message.extras[TavernVariableStore.chatExtrasKey];
    if (raw is Map) return raw.cast<String, dynamic>();
    return const <String, dynamic>{};
  }

  static Map<String, dynamic> _deepCopy(Map<dynamic, dynamic> value) {
    final decoded = jsonDecode(jsonEncode(value));
    if (decoded is Map) return decoded.cast<String, dynamic>();
    return <String, dynamic>{};
  }
}
