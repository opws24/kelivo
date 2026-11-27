import 'dart:convert';

import '../models/tavern_variable_scope.dart';

typedef TavernJsExecutor = Future<void> Function(String script);
typedef TavernRawGenerator =
    Future<String> Function(Map<String, dynamic> config);

/// Parsed JavaScript channel message.
class TavernBridgeRequest {
  const TavernBridgeRequest({
    required this.id,
    required this.method,
    required this.args,
  });

  final int id;
  final String method;
  final List<dynamic> args;
}

/// JS → Dart half of the card bridge.
///
/// Every request is answered through `window.__thResolve(id, result, error)`.
/// Read-only helpers run in `shim.js`; only state writes and host actions reach
/// this class.
class TavernBridge {
  TavernBridge({
    required this.execute,
    required this.replaceVariables,
    required this.setChatMessages,
    required this.createChatMessages,
    required this.deleteChatMessages,
    required this.triggerSlash,
    required this.sendMessage,
    required this.fillComposer,
    required this.injectPrompts,
    required this.uninjectPrompts,
    required this.replaceMvuData,
    required this.parseMvuMessage,
    required this.log,
    this.getWorldbookNames,
    this.getWorldbook,
    this.replaceWorldbook,
    this.createWorldbookEntries,
    this.deleteWorldbookEntries,
    this.getCharWorldbookNames,
    this.rebindCharWorldbooks,
    this.generateRaw,
  });

  final TavernJsExecutor execute;
  final Future<void> Function(
    TavernVariableScope scope,
    Map<String, dynamic> value,
    String? messageId,
  )
  replaceVariables;
  final Future<void> Function(List<dynamic> messages) setChatMessages;
  final Future<void> Function(List<dynamic> messages) createChatMessages;
  final Future<void> Function(List<dynamic> ids) deleteChatMessages;
  final Future<String> Function(String command) triggerSlash;
  final Future<void> Function(String text) sendMessage;
  final Future<void> Function(String text) fillComposer;
  final Future<void> Function(List<dynamic> prompts) injectPrompts;
  final Future<void> Function(List<dynamic> ids) uninjectPrompts;
  final Future<void> Function(Map<String, dynamic> data, String? messageId)
  replaceMvuData;
  final Future<Map<String, dynamic>?> Function(
    String message,
    Map<String, dynamic>? oldData,
  )
  parseMvuMessage;
  final void Function(String message) log;
  final Future<List<String>> Function()? getWorldbookNames;
  final Future<List<Map<String, dynamic>>> Function(String name)? getWorldbook;
  final Future<void> Function(String name, List<dynamic> entries)?
  replaceWorldbook;
  final Future<List<Map<String, dynamic>>> Function(
    String name,
    List<dynamic> entries,
  )?
  createWorldbookEntries;
  final Future<void> Function(String name, List<dynamic> uids)?
  deleteWorldbookEntries;
  final Future<Map<String, dynamic>> Function()? getCharWorldbookNames;
  final Future<void> Function(List<dynamic> names)? rebindCharWorldbooks;
  final TavernRawGenerator? generateRaw;

  /// Handles one raw JavaScript channel payload.
  Future<void> handleMessage(String raw) async {
    TavernBridgeRequest request;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      request = TavernBridgeRequest(
        id: (decoded['id'] as num).toInt(),
        method: (decoded['method'] ?? '').toString(),
        args: decoded['args'] is List ? decoded['args'] as List : const [],
      );
    } catch (e) {
      log('[bridge] invalid payload: $e');
      return;
    }

    Object? result;
    String? error;
    try {
      result = await _dispatch(request.method, request.args);
    } catch (e) {
      error = e.toString();
    }
    await execute(
      'window.__thResolve(${request.id}, ${_json(result)}, '
      '${_json(error)});',
    );
  }

  Future<Object?> _dispatch(String method, List<dynamic> args) async {
    switch (method) {
      case 'variables.replace':
        final value = _map(args, 0);
        final options = _map(args, 1);
        await replaceVariables(_scope(options), value, _messageId(options));
        return null;
      case 'chat.setMessages':
        await setChatMessages(args.isEmpty ? const [] : args[0] as List);
        return null;
      case 'chat.createMessages':
        await createChatMessages(args.isEmpty ? const [] : args[0] as List);
        return null;
      case 'chat.deleteMessages':
        await deleteChatMessages(args.isEmpty ? const [] : args[0] as List);
        return null;
      case 'slash.trigger':
        return triggerSlash(args.isEmpty ? '' : args[0].toString());
      case 'composer.send':
        final text = args.isEmpty ? '' : args[0].toString().trim();
        if (text.isEmpty) throw StateError('cannot send an empty message');
        await sendMessage(text);
        return null;
      case 'composer.fill':
        await fillComposer(args.isEmpty ? '' : args[0].toString());
        return null;
      case 'prompts.inject':
        await injectPrompts(args.isEmpty ? const [] : args[0] as List);
        return null;
      case 'prompts.uninject':
        await uninjectPrompts(args.isEmpty ? const [] : args[0] as List);
        return null;
      case 'mvu.replace':
        await replaceMvuData(_map(args, 0), _messageId(_map(args, 1)));
        return null;
      case 'mvu.parse':
        return parseMvuMessage(
          args.isEmpty ? '' : args[0].toString(),
          args.length > 1 ? _nullableMap(args[1]) : null,
        );
      case 'worldbook.getNames':
        final handler = getWorldbookNames;
        if (handler == null) {
          throw UnsupportedError('worldbook.getNames unavailable');
        }
        return handler();
      case 'worldbook.get':
        final handler = getWorldbook;
        if (handler == null) {
          throw UnsupportedError('worldbook.get unavailable');
        }
        return handler(args.isEmpty ? '' : args[0].toString());
      case 'worldbook.replace':
        final handler = replaceWorldbook;
        if (handler == null) {
          throw UnsupportedError('worldbook.replace unavailable');
        }
        await handler(
          args.isEmpty ? '' : args[0].toString(),
          args.length > 1 && args[1] is List ? args[1] as List : const [],
        );
        return null;
      case 'worldbook.createEntries':
        final handler = createWorldbookEntries;
        if (handler == null) {
          throw UnsupportedError('worldbook.createEntries unavailable');
        }
        return handler(
          args.isEmpty ? '' : args[0].toString(),
          args.length > 1 && args[1] is List ? args[1] as List : const [],
        );
      case 'worldbook.deleteEntries':
        final handler = deleteWorldbookEntries;
        if (handler == null) {
          throw UnsupportedError('worldbook.deleteEntries unavailable');
        }
        await handler(
          args.isEmpty ? '' : args[0].toString(),
          args.length > 1 && args[1] is List ? args[1] as List : const [],
        );
        return null;
      case 'worldbook.getCharNames':
        final handler = getCharWorldbookNames;
        if (handler == null) {
          throw UnsupportedError('worldbook.getCharNames unavailable');
        }
        return handler();
      case 'worldbook.rebindChar':
        final handler = rebindCharWorldbooks;
        if (handler == null) {
          throw UnsupportedError('worldbook.rebindChar unavailable');
        }
        await handler(
          args.isEmpty || args[0] is! List ? const [] : args[0] as List,
        );
        return null;
      case 'generate.raw':
        final handler = generateRaw;
        if (handler == null) {
          throw UnsupportedError('generate.raw unavailable');
        }
        return handler(_map(args, 0));
      default:
        throw UnsupportedError('unknown bridge method: $method');
    }
  }

  Future<void> emit(String event, Object? data) {
    return execute('window.__thEmit(${_json(event)}, ${_json(data)});');
  }

  Future<void> updateState(Map<String, dynamic> state) {
    return execute('window.__thUpdateState(${_json(state)});');
  }

  /// Escapes characters that terminate JavaScript source strings.
  static String _json(Object? value) =>
      jsonEncode(value).replaceAll(' ', r'\u2028').replaceAll(' ', r'\u2029');

  static Map<String, dynamic> _map(List<dynamic> args, int index) {
    if (index >= args.length) return <String, dynamic>{};
    return _nullableMap(args[index]) ?? <String, dynamic>{};
  }

  static Map<String, dynamic>? _nullableMap(Object? value) {
    if (value is! Map) return null;
    return value.map((key, item) => MapEntry(key.toString(), item));
  }

  static TavernVariableScope _scope(Map<String, dynamic> options) {
    return switch ((options['type'] ?? 'message').toString()) {
      'global' => TavernVariableScope.global,
      'character' => TavernVariableScope.character,
      'chat' => TavernVariableScope.chat,
      'preset' => TavernVariableScope.preset,
      _ => TavernVariableScope.message,
    };
  }

  static String? _messageId(Map<String, dynamic> options) {
    final raw = options['message_id'];
    return raw?.toString();
  }
}
