import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../utils/assistant_regex.dart';
import '../../../utils/platform_utils.dart';
import '../../models/assistant.dart';
import '../../models/assistant_regex.dart';
import '../../models/chat_message.dart';
import '../../models/conversation.dart';
import '../../models/preset/chat_preset.dart';
import '../../models/world_book.dart';
import '../../providers/assistant_provider.dart';
import '../../providers/preset_provider.dart';
import '../../providers/user_provider.dart';
import '../../providers/world_book_provider.dart';
import '../../services/chat/chat_service.dart';
import '../../services/preset/preset_binding_resolver.dart';
import '../../services/sillytavern/character_card_mapping.dart';
import '../models/tavern_card.dart';
import '../models/tavern_context.dart';
import '../models/tavern_diagnostics.dart';
import '../models/tavern_floor.dart';
import '../models/tavern_variable_scope.dart';
import '../services/tavern_bridge.dart';
import '../services/tavern_event_bus.dart';
import '../services/tavern_extension_store.dart';
import '../services/tavern_html_builder.dart';
import '../services/tavern_init_var_sources.dart';
import '../services/tavern_mvu_parser.dart';
import '../services/tavern_mvu_service.dart';
import '../services/tavern_variable_snapshot.dart';
import '../services/tavern_variable_store.dart';
import '../services/tavern_worldbook_mapper.dart';
import '../tavern_settings.dart';

/// Owns the frontend-card runtime for the current chat.
///
/// Cards are rendered inline by the message list; each live card opens its own
/// WebView but shares this controller's variable snapshot, MVU state and event
/// bus. The controller also keeps the per-floor TavernHelper state that the
/// card shims read synchronously.
class TavernPanelController extends ChangeNotifier {
  TavernPanelController({
    required this.chatService,
    required this.store,
    required this.mvu,
    required this.worldBooks,
    required this.assistants,
    required this.presets,
    required this.users,
    required this.settings,
    this.extensions,
    this.generateRaw,
  }) : _enabled = settings.enabled {
    _events = TavernEventBus.instance.stream.listen(_onTavernEvent);
    chatService.addListener(_onChatServiceChanged);
    presets.addListener(_onBindingChanged);
    assistants.addListener(_onBindingChanged);
    extensions?.addListener(_onBindingChanged);
    // The controller is first read during HomePage build; defer so the first
    // notify cannot run while that build is still in progress.
    scheduleMicrotask(() {
      if (!_disposed) unawaited(refresh());
    });
  }

  static final RegExp _suotMarker = RegExp(r'<SUOT\b', caseSensitive: false);

  final ChatService chatService;
  final TavernVariableStore store;
  final TavernMvuService mvu;
  final WorldBookProvider worldBooks;
  final AssistantProvider assistants;
  final PresetProvider presets;
  final UserProvider users;
  final TavernSettings settings;
  final TavernExtensionStore? extensions;
  final TavernRawGenerator? generateRaw;

  bool _enabled;
  bool _disposed = false;
  bool _refreshing = false;
  bool _refreshQueued = false;
  int _stateRevision = 0;
  int _mvuEpoch = 0;
  int _lastMessageCount = -1;
  String _lastVersionSignature = '';
  bool _initialized = false;

  String? _conversationId;
  TavernContext? _context;
  List<TavernCard> _cards = const <TavernCard>[];
  List<AssistantRegex> _presetRules = const <AssistantRegex>[];
  Map<String, int> _cardCountsByMessage = const <String, int>{};
  List<TavernFloor> _floors = const <TavernFloor>[];
  Map<String, dynamic> _state = const <String, dynamic>{};
  TavernDiagnostics _diagnostics = const TavernDiagnostics();
  final Set<String> _backfilled = <String>{};
  final List<String> _logs = <String>[];
  String _lastRefreshLog = '';
  String? _lastHintLog;

  final Map<int, TavernBridge> _bridges = <int, TavernBridge>{};
  int _nextBridgeId = 1;
  Future<void> Function(String text)? _sendTextHandler;
  Future<void> Function(String text)? _fillComposerHandler;
  StreamSubscription<TavernEvent>? _events;
  Timer? _refreshTimer;
  String? _shimSource;
  final Map<String, String> _libraryCache = <String, String>{};
  Map<String, String>? _styles;

  bool get enabled => _enabled;
  bool get mvuEnabled => settings.mvuEnabled;
  bool get loading => _refreshing && !_initialized;
  List<TavernCard> get cards => _cards;
  Map<String, int> get cardCountsByMessage => _cardCountsByMessage;
  List<AssistantRegex> get presetVisualRules => <AssistantRegex>[
    ..._presetRules.where(
      (rule) =>
          rule.enabled &&
          rule.visualOnly &&
          rule.scopes.contains(AssistantRegexScope.assistant),
    ),
    ...(extensions?.activeVisualRegexRules() ?? const <AssistantRegex>[]),
  ];
  int get stateRevision => _stateRevision;

  /// Bumped when the deferred MVU backfill finishes; live cards reload once so
  /// their initial render sees the computed per-floor variables.
  int get mvuEpoch => _mvuEpoch;
  Map<String, dynamic> get state => _state;
  bool get stateReady => _state.isNotEmpty;

  /// Conversation whose state/cards the controller currently holds.
  ///
  /// Prefer the id embedded in the built state: during a switch the controller
  /// can already point at the new chat while the old snapshot is still live.
  String? get conversationId {
    final built = _state['conversationId'];
    if (built is String && built.isNotEmpty) return built;
    return _conversationId;
  }

  TavernDiagnostics get diagnostics => _diagnostics;
  List<String> get logs => List<String>.unmodifiable(_logs);

  /// Desktop does not ship embedded cards; the chat keeps the raw HTML there.
  bool get supported => PlatformUtils.isMobile;

  /// Registers one card WebView. Every view gets its own bridge id so responses
  /// resolve in the document that asked, while all views share the state.
  int registerBridge(TavernJsExecutor execute) {
    final id = _nextBridgeId++;
    final bridge = TavernBridge(
      execute: execute,
      replaceVariables: _replaceVariables,
      setChatMessages: _setChatMessages,
      createChatMessages: _createChatMessages,
      deleteChatMessages: _deleteChatMessages,
      triggerSlash: _triggerSlash,
      sendMessage: _sendComposerMessage,
      fillComposer: _fillComposer,
      injectPrompts: _injectPrompts,
      uninjectPrompts: _uninjectPrompts,
      replaceMvuData: _replaceMvuData,
      parseMvuMessage: _parseMvuMessage,
      log: log,
      getWorldbookNames: _getWorldbookNames,
      getWorldbook: _getWorldbook,
      replaceWorldbook: _replaceWorldbook,
      createWorldbookEntries: _createWorldbookEntries,
      deleteWorldbookEntries: _deleteWorldbookEntries,
      getCharWorldbookNames: _getCharWorldbookNames,
      rebindCharWorldbooks: _rebindCharWorldbooks,
      generateRaw: _generateRaw,
    );
    _bridges[id] = bridge;
    if (_state.isNotEmpty) unawaited(bridge.updateState(_state));
    return id;
  }

  void unregisterBridge(int id) {
    _bridges.remove(id);
  }

  Future<void> handleBridgeMessage(int bridgeId, String message) async {
    await _bridges[bridgeId]?.handleMessage(message);
  }

  Future<void> updateBridgeState(int bridgeId) async {
    final bridge = _bridges[bridgeId];
    if (bridge == null || _state.isEmpty) return;
    await bridge.updateState(_state);
  }

  /// Called by the chat surface once; every inline card sends through it.
  void setSendHandler(Future<void> Function(String text) handler) {
    _sendTextHandler = handler;
  }

  /// Mirrors a card's "fill only" mode into the chat composer.
  void setFillComposerHandler(Future<void> Function(String text) handler) {
    _fillComposerHandler = handler;
  }

  Future<void> _sendComposerMessage(String text) async {
    final handler = _sendTextHandler;
    if (handler == null) {
      throw StateError('sending is unavailable in this view');
    }
    await handler(text);
  }

  Future<void> _fillComposer(String text) async {
    final handler = _fillComposerHandler;
    if (handler == null) return;
    await handler(text);
  }

  void log(String message) {
    _logs.add(message);
    if (_logs.length > 200) _logs.removeRange(0, _logs.length - 200);
  }

  Future<void> setEnabled(bool value) async {
    if (_enabled == value) return;
    _enabled = value;
    notifyListeners();
    await settings.setEnabled(value);
    if (value) {
      await refresh();
    } else {
      _cards = const <TavernCard>[];
      _cardCountsByMessage = const <String, int>{};
      _presetRules = const <AssistantRegex>[];
      _floors = const <TavernFloor>[];
      _state = const <String, dynamic>{};
      _context = null;
      _diagnostics = TavernDiagnostics(enabled: false, supported: supported);
      notifyListeners();
    }
  }

  Future<void> setMvuEnabled(bool value) async {
    await settings.setMvuEnabled(value);
    final cid = _conversationId;
    if (cid != null) _backfilled.remove(cid);
    await refresh();
  }

  Future<void> setBridgeAllowWrite(bool value) async {
    await settings.setBridgeAllowWrite(value);
    notifyListeners();
  }

  Future<void> setBridgeAllowGenerateRaw(bool value) async {
    await settings.setBridgeAllowGenerateRaw(value);
    notifyListeners();
  }

  Future<void> setBridgeGenerateRawDailyLimit(int limit) async {
    await settings.setBridgeGenerateRawDailyLimit(limit);
    notifyListeners();
  }

  /// Clears chat-scoped and per-message variables for the current chat.
  Future<void> clearChatVariables() async {
    final cid = _conversationId;
    final context = _context;
    if (cid == null || context == null) return;
    try {
      await store.replace(TavernVariableScope.chat, context, {});
      for (final message in chatService.getMessages(cid)) {
        if (!message.extras.containsKey(TavernVariableStore.chatExtrasKey)) {
          continue;
        }
        final extras = <String, dynamic>{...message.extras}
          ..remove(TavernVariableStore.chatExtrasKey);
        await chatService.updateMessageExtras(cid, message.id, extras);
      }
      _backfilled.remove(cid);
    } catch (e, st) {
      log('[variables] clear failed: $e\n$st');
    }
    await refresh();
  }

  /// Builds the complete self-contained document for one inline card.
  Future<String?> buildCardHtml(TavernCard card) async {
    if (!stateReady) return null;
    _shimSource ??= await rootBundle.loadString('assets/tavern/shim.js');
    final libraryNames = TavernHtmlBuilder.detectLibraries(card.html);
    final libraries = await _librariesFor(libraryNames);
    final styles = _styles ??= await _loadStyles();
    return TavernHtmlBuilder.build(
      card: card,
      state: _state,
      shim: _shimSource!,
      libraries: libraries,
      styles: styles,
      libraryNames: libraryNames,
    );
  }

  Future<Map<String, String>> _loadStyles() async {
    final result = <String, String>{};
    try {
      result['toastr.min.css'] = await rootBundle.loadString(
        'assets/tavern/toastr.min.css',
      );
    } catch (e) {
      log('[assets] failed to load toastr.min.css: $e');
    }
    return result;
  }

  Future<Map<String, String>> _librariesFor(Set<String> names) async {
    final result = <String, String>{};
    for (final name in names) {
      var source = _libraryCache[name];
      if (source == null) {
        try {
          source = await rootBundle.loadString('assets/tavern/$name');
          _libraryCache[name] = source;
        } catch (e) {
          log('[assets] failed to load $name: $e');
          continue;
        }
      }
      result[name] = source;
    }
    return result;
  }

  void refreshSoon() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer(const Duration(milliseconds: 120), () {
      unawaited(refresh());
    });
  }

  Future<void> refresh() async {
    if (_disposed || !_enabled || !supported) return;
    if (_refreshing) {
      _refreshQueued = true;
      return;
    }
    _refreshing = true;
    try {
      await _doRefresh();
    } catch (e, st) {
      log('[refresh] $e\n$st');
      _diagnostics = _diagnostics.copyWith(lastError: '$e');
      if (!_disposed) notifyListeners();
    } finally {
      _refreshing = false;
      _initialized = true;
      if (_refreshQueued && !_disposed) {
        _refreshQueued = false;
        unawaited(refresh());
      }
    }
  }

  Future<void> _doRefresh() async {
    final cid = chatService.currentConversationId;
    if (cid == null || cid.isEmpty) {
      _clearConversationState();
      return;
    }
    final conversation = chatService.getConversation(cid);
    if (conversation == null) {
      _clearConversationState();
      return;
    }
    _conversationId = cid;

    // The provider is created lazily; a refresh triggered during the first
    // frame can otherwise run before the stored presets exist.
    try {
      await presets.loaded;
    } catch (_) {
      // Diagnostics below report the missing binding; the chat must still run.
    }
    if (_disposed || chatService.currentConversationId != cid) return;

    final allMessages = chatService.getMessages(cid);
    _lastMessageCount = allMessages.length;
    _lastVersionSignature = conversation.versionSelections.toString();
    final assistant = _assistantFor(conversation);
    final presetId = _presetIdFor(assistant, conversation);
    final preset = presetId == null ? null : presets.byId(presetId);
    final presetRules = mapPresetRegexScripts(preset);
    _presetRules = presetRules;
    // Frontend-card presets commonly turn a plain text block into an HTML
    // fence through a visual-only regex. The chat renderer owns that transform
    // for its own text, so the card extractor must apply the same rules (with
    // floor depth) before looking for fences.
    final cardRegexRules = <AssistantRegex>[
      ...?assistant?.regexRules,
      ...presetRules,
    ];
    final selected = store.selectedMessages(cid);
    final cards = <TavernCard>[];
    final cardCounts = <String, int>{};
    for (var index = 0; index < selected.length; index++) {
      final message = selected[index];
      final extracted = TavernCardExtractor.extractFromMessage(
        _applyCardRegex(
          message,
          depth: selected.length - 1 - index,
          rules: cardRegexRules,
        ),
        floorIndex: index,
      );
      if (extracted.isEmpty) continue;
      cards.addAll(extracted);
      cardCounts[message.id] = (cardCounts[message.id] ?? 0) + extracted.length;
    }
    ChatMessage? latestAssistant;
    for (var index = selected.length - 1; index >= 0; index--) {
      if (selected[index].role == 'assistant') {
        latestAssistant = selected[index];
        break;
      }
    }
    final latestHasSuot =
        latestAssistant != null &&
        _suotMarker.hasMatch(latestAssistant.content);
    final latestHasHtmlCard =
        latestAssistant != null && cardCounts.containsKey(latestAssistant.id);
    final enabledPresetRules = presetRules.where((rule) => rule.enabled).length;
    final visualRuleCount = presetRules
        .where(
          (rule) =>
              rule.enabled &&
              rule.visualOnly &&
              rule.scopes.contains(AssistantRegexScope.assistant),
        )
        .length;
    _diagnostics = TavernDiagnostics(
      enabled: _enabled,
      supported: supported,
      conversationId: cid,
      conversationTitle: conversation.title,
      messageCount: allMessages.length,
      presetId: preset?.id,
      presetName: preset?.name,
      presetRawPresent: preset?.raw != null,
      presetRuleCount: enabledPresetRules,
      visualRuleCount: visualRuleCount,
      cardCount: cards.length,
      hasLatestAssistant: latestAssistant != null,
      latestHasSuot: latestHasSuot,
      latestHasHtmlCard: latestHasHtmlCard,
      refreshedAt: DateTime.now(),
    );
    _logRefresh(
      selectedCount: selected.length,
      preset: preset,
      presetRuleCount: enabledPresetRules,
      visualRuleCount: visualRuleCount,
      cardCount: cards.length,
      latestHasSuot: latestHasSuot,
      latestHasHtmlCard: latestHasHtmlCard,
    );
    _cards = cards;
    _cardCountsByMessage = cardCounts;

    final assistantId = conversation.assistantId?.trim().isNotEmpty == true
        ? conversation.assistantId!.trim()
        : (assistant?.id ?? '');
    final context = TavernContext(
      conversationId: cid,
      assistantId: assistantId,
      presetId: presetId,
    );
    _context = context;

    final shouldBackfill = settings.mvuEnabled && _backfilled.add(cid);
    final rawSnapshot = await store.snapshot(context);
    final extVars = extensions?.activeVariables() ?? const <String, dynamic>{};
    final snapshot = extVars.isEmpty
        ? rawSnapshot
        : TavernVariableSnapshot(
            global: <String, dynamic>{...extVars, ...rawSnapshot.global},
            chat: rawSnapshot.chat,
            character: rawSnapshot.character,
            preset: rawSnapshot.preset,
            message: rawSnapshot.message,
          );
    var userName = users.name.trim().isEmpty ? 'User' : users.name.trim();
    final assistantLabel = (assistant?.name ?? '').trim();
    final assistantName = assistantLabel.isEmpty ? 'Assistant' : assistantLabel;
    final floors = TavernFloorMapper.build(
      messages: allMessages,
      versionSelections: conversation.versionSelections,
      userName: userName,
      assistantName: assistantName,
      contentTransform: TavernCardExtractor.stripCardBlocks,
    );
    _floors = floors;

    _state = <String, dynamic>{
      'conversationId': cid,
      'chatId': cid,
      'userName': userName,
      'characterName': assistantName,
      'characterId': assistantId,
      'lastMessageId': floors.length - 1,
      'floors': [
        // Full swipe arrays multiply the injected JSON; a 100-floor chat only
        // needs the selected text for cards to render.
        for (final floor in floors) floor.toChatMessageJson(),
      ],
      'variables': snapshot.toBridgeJson(),
      'mvuEnabled': settings.mvuEnabled,
      'macros': <String, dynamic>{'user': userName, 'char': assistantName},
    };
    _stateRevision++;
    notifyListeners();
    _broadcastState();

    if (shouldBackfill) {
      unawaited(_backfillMvuDeferred(cid, context, selected));
    }
  }

  /// The first refresh must not wait for a hundred floors of MVU parsing.
  /// Cards open immediately with the stored state; when the backfill finishes
  /// [mvuEpoch] bumps and the live cards reload once with the computed values.
  Future<void> _backfillMvuDeferred(
    String conversationId,
    TavernContext context,
    List<ChatMessage> selected,
  ) async {
    final startedAt = DateTime.now();
    await _backfillMvu(context, selected);
    if (_disposed || _conversationId != conversationId) return;
    _mvuEpoch++;
    final millis = DateTime.now().difference(startedAt).inMilliseconds;
    log('[mvu] backfill done in ${millis}ms');
    await refresh();
  }

  void _broadcastState() {
    for (final bridge in _bridges.values) {
      unawaited(bridge.updateState(_state));
    }
  }

  Future<void> _backfillMvu(
    TavernContext context,
    List<ChatMessage> selected,
  ) async {
    try {
      final sources = await collectTavernInitVarSources(
        worldBooks,
        context.assistantId.isEmpty ? null : context.assistantId,
      );
      await mvu.ensureInitialized(context, initVarSources: sources);
      for (final message in selected) {
        if (message.role != 'assistant') continue;
        await mvu.applyToMessage(context, message);
      }
    } catch (e, st) {
      log('[mvu] backfill failed: $e\n$st');
    }
  }

  ChatMessage _applyCardRegex(
    ChatMessage message, {
    required int depth,
    required List<AssistantRegex> rules,
  }) {
    if (rules.isEmpty || message.content.isEmpty) return message;
    final content = applyRegexRules(
      message.content,
      rules: rules,
      scope: AssistantRegexScope.assistant,
      target: AssistantRegexTransformTarget.visual,
      depth: depth,
    );
    if (content == message.content) return message;
    return message.copyWith(content: content);
  }

  void _clearConversationState() {
    _conversationId = null;
    _context = null;
    _cards = const <TavernCard>[];
    _cardCountsByMessage = const <String, int>{};
    _presetRules = const <AssistantRegex>[];
    _floors = const <TavernFloor>[];
    _state = const <String, dynamic>{};
    _diagnostics = TavernDiagnostics(enabled: _enabled, supported: supported);
    notifyListeners();
  }

  Assistant? _assistantFor(Conversation conversation) {
    final id = conversation.assistantId?.trim();
    if (id != null && id.isNotEmpty) {
      return assistants.getById(id) ?? assistants.currentAssistant;
    }
    return assistants.currentAssistant;
  }

  /// Mirrors the preset fallback used by generation, including the case where
  /// a conversation still points at a preset id that no longer exists.
  String? _presetIdFor(Assistant? assistant, Conversation conversation) {
    try {
      return PresetBinding.resolveEffectivePresetId(
        assistant: assistant,
        conversationExtras: conversation.extras,
        globalPresetId: presets.activePresetId,
        validId: (candidate) => presets.byId(candidate)?.id,
      );
    } catch (_) {
      return null;
    }
  }

  /// Records one compact line per distinct detection state, plus a hint when a
  /// `<SUOT>` block is present but no rule can turn it into a card.
  void _logRefresh({
    required int selectedCount,
    required ChatPreset? preset,
    required int presetRuleCount,
    required int visualRuleCount,
    required int cardCount,
    required bool latestHasSuot,
    required bool latestHasHtmlCard,
  }) {
    final line =
        '[refresh] messages=$selectedCount '
        'preset=${preset?.name ?? '<none>'} '
        'rules=$presetRuleCount/$visualRuleCount '
        'cards=$cardCount suot=$latestHasSuot html=$latestHasHtmlCard';
    if (line != _lastRefreshLog) {
      _lastRefreshLog = line;
      log(line);
    }

    String? hint;
    if (preset == null && latestHasSuot) {
      hint = 'no-preset';
    } else if (preset != null && preset.raw == null) {
      hint = 'no-raw';
    } else if (preset != null && presetRuleCount == 0 && latestHasSuot) {
      hint = 'no-rules';
    } else if (presetRuleCount > 0 && cardCount == 0 && latestHasSuot) {
      hint = 'no-card';
    }
    if (hint == null) {
      _lastHintLog = null;
      return;
    }
    if (hint == _lastHintLog) return;
    _lastHintLog = hint;
    log(switch (hint) {
      'no-preset' =>
        '[refresh] found <SUOT> but no preset is bound; bind one in Prompt presets.',
      'no-raw' =>
        '[refresh] preset "${preset?.name}" has no raw JSON; re-import it so '
            'its regex scripts are available.',
      'no-rules' =>
        '[refresh] preset "${preset?.name}" has no enabled regex scripts.',
      _ =>
        '[refresh] regexes ran but no card was extracted; inspect the '
            'visual rules above.',
    });
  }

  // ---------------------------------------------------------------------------
  // Bridge writes
  // ---------------------------------------------------------------------------

  Future<void> _replaceVariables(
    TavernVariableScope scope,
    Map<String, dynamic> value,
    String? messageId,
  ) async {
    final context = _context;
    if (context == null) return;
    var target = context;
    if (scope == TavernVariableScope.message) {
      final resolved = _resolveMessageId(messageId);
      if (resolved == null) return;
      target = context.copyWith(messageId: resolved);
    }
    await store.replace(scope, target, value);
    await refresh();
  }

  Future<void> _replaceMvuData(
    Map<String, dynamic> data,
    String? messageId,
  ) async {
    await _replaceVariables(TavernVariableScope.message, data, messageId);
  }

  Future<Map<String, dynamic>?> _parseMvuMessage(
    String message,
    Map<String, dynamic>? oldData,
  ) async {
    final result = TavernMvuParser.apply(
      message,
      oldData ?? const <String, dynamic>{},
    );
    return result.changed ? result.variables : null;
  }

  Future<void> _setChatMessages(List<dynamic> messages) async {
    for (final raw in messages) {
      if (raw is! Map) continue;
      final floor = _floorFor(raw['message_id']);
      if (floor == null) continue;
      try {
        final text = raw['message'];
        if (text is String && text != floor.content) {
          await chatService.updateMessage(floor.messageId, content: text);
        }
        final hidden = raw['is_hidden'];
        if (hidden is bool) {
          await _setHidden(floor, hidden);
        }
        final swipe = raw['swipe_id'];
        if (swipe is num) {
          await _selectSwipe(floor, swipe.toInt());
        }
      } catch (e) {
        log('[chat.setMessages] ${floor.messageId}: $e');
      }
    }
    await refresh();
  }

  void _requireWritePermission(String action) {
    if (!settings.bridgeAllowWrite) {
      throw StateError('已禁止前端卡执行 $action（可在 设置 → 酒馆前端 中开启）');
    }
  }

  Future<void> _createChatMessages(List<dynamic> messages) async {
    _requireWritePermission('创建消息');
    final cid = _conversationId;
    if (cid == null || messages.isEmpty) return;
    for (final raw in messages) {
      if (raw is! Map) continue;
      final role = (raw['role'] ?? 'assistant').toString().trim();
      final content = (raw['message'] ?? raw['content'] ?? '').toString();
      final added = await chatService.addMessage(
        conversationId: cid,
        role: role.isEmpty ? 'assistant' : role,
        content: content,
      );
      if (raw['is_hidden'] == true) {
        await chatService.updateMessageExtras(cid, added.id, <String, dynamic>{
          ...added.extras,
          'tavern.hidden': true,
        });
      }
    }
    await refresh();
  }

  Future<void> _deleteChatMessages(List<dynamic> ids) async {
    _requireWritePermission('删除消息');
    final cid = _conversationId;
    if (cid == null || ids.isEmpty) return;
    final targetIds = <String>{};
    for (final raw in ids) {
      final floor = _floorFor(raw);
      if (floor != null) {
        targetIds.add(floor.messageId);
      } else if (raw is String && raw.trim().isNotEmpty) {
        targetIds.add(raw.trim());
      }
    }
    if (targetIds.isEmpty) return;
    await chatService.deleteMessages(
      conversationId: cid,
      messageIds: targetIds,
      versionSelectionChanges: const <String, int?>{},
    );
    await refresh();
  }

  Future<String> _triggerSlash(String command) async {
    final text = command.trim();
    final lower = text.toLowerCase();
    if (lower == '/hide' || lower.startsWith('/hide ')) {
      await _setHiddenForCurrent(true);
      return '';
    }
    if (lower == '/unhide' || lower.startsWith('/unhide ')) {
      await _setHiddenForCurrent(false);
      return '';
    }
    if (lower.startsWith('/send ')) {
      final body = text.substring(6).trim();
      if (body.isNotEmpty) await _sendComposerMessage(body);
      return '';
    }
    if (lower.startsWith('/echo ')) {
      final body = text.substring(6).trim();
      log('[slash.echo] $body');
      return body;
    }
    if (lower.startsWith('/getvar ')) {
      final key = text.substring(8).trim();
      final ctx = _context;
      if (ctx == null || key.isEmpty) return '';
      final vars = await store.read(TavernVariableScope.chat, ctx);
      final value = vars[key];
      return value == null ? '' : value.toString();
    }
    if (lower.startsWith('/setvar ')) {
      final rest = text.substring(8).trim();
      final ctx = _context;
      if (ctx == null || rest.isEmpty) return '';
      String? key;
      String value = '';
      if (rest.startsWith('key=')) {
        final space = rest.indexOf(' ');
        if (space > 4) {
          key = rest.substring(4, space).trim();
          value = rest.substring(space + 1).trim();
        }
      } else {
        final space = rest.indexOf(' ');
        if (space > 0) {
          key = rest.substring(0, space).trim();
          value = rest.substring(space + 1).trim();
        }
      }
      if (key != null && key.isNotEmpty) {
        final vars = Map<String, dynamic>.from(
          await store.read(TavernVariableScope.chat, ctx),
        );
        vars[key] = value;
        await store.replace(TavernVariableScope.chat, ctx, vars);
        await refresh();
      }
      return value;
    }
    throw UnsupportedError(
      'slash command not supported yet: ${text.split(' ').first}',
    );
  }

  WorldBook? _findWorldBookByName(String name) {
    final target = name.trim();
    if (target.isEmpty) return null;
    for (final book in worldBooks.books) {
      if (book.name == target || book.id == target) return book;
    }
    return null;
  }

  String? get _activeAssistantId {
    final raw = _context?.assistantId.trim() ?? '';
    return raw.isEmpty ? null : raw;
  }

  Future<List<String>> _getWorldbookNames() async {
    return worldBooks.books.map((b) => b.name).toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> _getWorldbook(String name) async {
    final book = _findWorldBookByName(name);
    if (book == null) return const <Map<String, dynamic>>[];
    return TavernWorldbookMapper.bookToList(book);
  }

  Future<void> _replaceWorldbook(String name, List<dynamic> rawEntries) async {
    _requireWritePermission('覆盖世界书');
    final existing = _findWorldBookByName(name);
    final entries = <WorldBookEntry>[
      for (var i = 0; i < rawEntries.length; i++)
        if (rawEntries[i] is Map)
          TavernWorldbookMapper.entryFromMap(
            (rawEntries[i] as Map).cast<String, dynamic>(),
            fallbackId: 'wb-$i',
          ),
    ];
    if (existing == null) {
      final created = WorldBook(
        id: 'wb-${DateTime.now().microsecondsSinceEpoch}',
        name: name.trim().isEmpty ? 'Untitled' : name.trim(),
        entries: entries,
      );
      await worldBooks.addBook(created);
    } else {
      await worldBooks.updateBook(existing.copyWith(entries: entries));
    }
  }

  Future<List<Map<String, dynamic>>> _createWorldbookEntries(
    String name,
    List<dynamic> rawEntries,
  ) async {
    _requireWritePermission('写入世界书条目');
    final created = <WorldBookEntry>[
      for (var i = 0; i < rawEntries.length; i++)
        if (rawEntries[i] is Map)
          TavernWorldbookMapper.entryFromMap(
            (rawEntries[i] as Map).cast<String, dynamic>(),
            fallbackId: 'wb-${DateTime.now().microsecondsSinceEpoch}-$i',
          ),
    ];
    if (created.isEmpty) return const <Map<String, dynamic>>[];
    final existing = _findWorldBookByName(name);
    if (existing == null) {
      final book = WorldBook(
        id: 'wb-${DateTime.now().microsecondsSinceEpoch}',
        name: name.trim().isEmpty ? 'Untitled' : name.trim(),
        entries: created,
      );
      await worldBooks.addBook(book);
    } else {
      await worldBooks.updateBook(
        existing.copyWith(entries: [...existing.entries, ...created]),
      );
    }
    return <Map<String, dynamic>>[
      for (var i = 0; i < created.length; i++)
        TavernWorldbookMapper.entryToMap(created[i], i),
    ];
  }

  Future<void> _deleteWorldbookEntries(String name, List<dynamic> uids) async {
    _requireWritePermission('删除世界书条目');
    final existing = _findWorldBookByName(name);
    if (existing == null || uids.isEmpty) return;
    final targets = uids.map((e) => e.toString()).toSet();
    final remaining = <WorldBookEntry>[];
    for (var i = 0; i < existing.entries.length; i++) {
      final entry = existing.entries[i];
      if (targets.contains(entry.id) || targets.contains(i.toString())) {
        continue;
      }
      remaining.add(entry);
    }
    await worldBooks.updateBook(existing.copyWith(entries: remaining));
  }

  Future<Map<String, dynamic>> _getCharWorldbookNames() async {
    final activeIds = worldBooks.activeBookIdsFor(_activeAssistantId);
    final names = <String>[];
    for (final id in activeIds) {
      final book = worldBooks.getById(id);
      if (book != null) names.add(book.name);
    }
    return <String, dynamic>{
      'primary': names.isEmpty ? null : names.first,
      'additional': names.length > 1 ? names.sublist(1) : const <String>[],
    };
  }

  Future<void> _rebindCharWorldbooks(List<dynamic> names) async {
    _requireWritePermission('修改角色绑定世界书');
    final ids = <String>[];
    for (final raw in names) {
      final book = _findWorldBookByName(raw.toString());
      if (book != null) ids.add(book.id);
    }
    await worldBooks.setActiveBookIds(ids, assistantId: _activeAssistantId);
  }

  Future<String> _generateRaw(Map<String, dynamic> config) async {
    if (!settings.bridgeAllowGenerateRaw) {
      throw StateError('已禁止前端卡调用后台静默生成（可在 设置 → 酒馆前端 中开启）');
    }
    final allowed = await settings.consumeGenerateRawQuota();
    if (!allowed) {
      throw StateError(
        '今日前端卡静默生成次数已达上限（${settings.bridgeGenerateRawDailyLimit} 次），可在 设置 → 酒馆前端 调整',
      );
    }
    final generator = generateRaw;
    if (generator == null) {
      throw UnsupportedError('generateRaw is not configured');
    }
    return generator(config);
  }

  Future<void> _setHiddenForCurrent(bool hidden) async {
    final selected = _floors;
    if (selected.isEmpty) return;
    await _setHidden(selected.last, hidden);
    await refresh();
  }

  Future<void> _setHidden(TavernFloor floor, bool hidden) async {
    final cid = _conversationId;
    if (cid == null) return;
    ChatMessage? message;
    for (final candidate in chatService.getMessages(cid)) {
      if (candidate.id == floor.messageId) {
        message = candidate;
        break;
      }
    }
    if (message == null) return;
    final extras = <String, dynamic>{...message.extras};
    if (hidden) {
      extras['tavern.hidden'] = true;
    } else {
      extras.remove('tavern.hidden');
    }
    await chatService.updateMessageExtras(cid, floor.messageId, extras);
  }

  Future<void> _selectSwipe(TavernFloor floor, int swipeIndex) async {
    final cid = _conversationId;
    if (cid == null) return;
    final versions =
        chatService
            .getMessages(cid)
            .where(
              (message) => (message.groupId ?? message.id) == floor.groupId,
            )
            .toList()
          ..sort((a, b) => a.version.compareTo(b.version));
    if (swipeIndex < 0 || swipeIndex >= versions.length) return;
    await chatService.setSelectedVersion(
      cid,
      floor.groupId,
      versions[swipeIndex].version,
    );
  }

  Future<void> _injectPrompts(List<dynamic> prompts) async {
    final cid = _conversationId;
    if (cid == null) return;
    final normalized = <Map<String, dynamic>>[];
    for (var index = 0; index < prompts.length; index++) {
      final prompt = prompts[index];
      if (prompt is! Map) continue;
      normalized.add(<String, dynamic>{
        ...prompt.map((key, value) => MapEntry(key.toString(), value)),
        'id':
            (prompt['id'] ??
                    'kelivo-${DateTime.now().microsecondsSinceEpoch}-$index')
                .toString(),
      });
    }
    await chatService.updateConversationExtras(cid, (extras) {
      final existing = extras['tavern.injections'];
      final list = <Map<String, dynamic>>[
        if (existing is List)
          for (final item in existing)
            if (item is Map)
              item.map((key, value) => MapEntry(key.toString(), value)),
        ...normalized,
      ];
      return <String, dynamic>{...extras, 'tavern.injections': list};
    });
  }

  Future<void> _uninjectPrompts(List<dynamic> ids) async {
    final cid = _conversationId;
    if (cid == null) return;
    final targets = ids.map((id) => id.toString()).toSet();
    await chatService.updateConversationExtras(cid, (extras) {
      final existing = extras['tavern.injections'];
      final list = <Map<String, dynamic>>[
        if (existing is List)
          for (final item in existing)
            if (item is Map && !targets.contains(item['id']?.toString()))
              item.map((key, value) => MapEntry(key.toString(), value)),
      ];
      return <String, dynamic>{...extras, 'tavern.injections': list};
    });
  }

  TavernFloor? _floorFor(Object? raw) {
    if (raw is num) {
      final index = raw.toInt();
      if (index >= 0 && index < _floors.length) return _floors[index];
    }
    if (raw is String) {
      final parsed = int.tryParse(raw);
      if (parsed != null && parsed >= 0 && parsed < _floors.length) {
        return _floors[parsed];
      }
      for (final floor in _floors) {
        if (floor.messageId == raw) return floor;
      }
    }
    return null;
  }

  String? _resolveMessageId(String? raw) {
    if (raw != null && raw.isNotEmpty) {
      final floor = _floorFor(raw);
      if (floor != null) return floor.messageId;
    }
    if (_floors.isNotEmpty) return _floors.last.messageId;
    final cid = _conversationId;
    if (cid == null) return null;
    final selected = store.selectedMessages(cid);
    return selected.isEmpty ? null : selected.last.id;
  }

  void _onChatServiceChanged() {
    if (_disposed || !_enabled) return;
    final cid = chatService.currentConversationId;
    if (cid != _conversationId) {
      refreshSoon();
      return;
    }
    if (cid == null) return;
    final count = chatService.getMessages(cid).length;
    final signature =
        chatService.getConversation(cid)?.versionSelections.toString() ?? '';
    if (count != _lastMessageCount || signature != _lastVersionSignature) {
      refreshSoon();
    }
  }

  void _onBindingChanged() {
    if (_disposed || !_enabled) return;
    refreshSoon();
  }

  void _onTavernEvent(TavernEvent event) {
    if (_disposed || !_enabled) return;
    if (event.conversationId != null &&
        _conversationId != null &&
        event.conversationId != _conversationId) {
      return;
    }
    final name = switch (event.type) {
      TavernEventType.chatChanged => 'CHAT_CHANGED',
      TavernEventType.messageSent => 'MESSAGE_SENT',
      TavernEventType.messageReceived => 'MESSAGE_RECEIVED',
      TavernEventType.messageUpdated => 'MESSAGE_UPDATED',
      TavernEventType.messageDeleted => 'MESSAGE_DELETED',
      TavernEventType.generationStarted => 'GENERATION_STARTED',
      TavernEventType.generationEnded => 'GENERATION_ENDED',
      TavernEventType.generationStopped => 'GENERATION_STOPPED',
    };
    final data = <String, dynamic>{
      if (event.messageId != null) 'message_id': event.messageId,
      ...event.data,
    };
    for (final bridge in _bridges.values) {
      unawaited(bridge.emit(name, data));
    }
    refreshSoon();
  }

  @override
  void dispose() {
    _disposed = true;
    _refreshTimer?.cancel();
    unawaited(_events?.cancel());
    _events = null;
    chatService.removeListener(_onChatServiceChanged);
    presets.removeListener(_onBindingChanged);
    assistants.removeListener(_onBindingChanged);
    extensions?.removeListener(_onBindingChanged);
    _bridges.clear();
    super.dispose();
  }
}
