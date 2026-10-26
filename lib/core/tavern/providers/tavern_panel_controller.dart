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
import '../services/tavern_html_builder.dart';
import '../services/tavern_init_var_sources.dart';
import '../services/tavern_mvu_parser.dart';
import '../services/tavern_mvu_service.dart';
import '../services/tavern_variable_store.dart';
import '../tavern_settings.dart';

/// Owns the single WebView-backed frontend panel for the current chat.
///
/// Card selection, MVU initialization and the state snapshot live here; the
/// widget layer only renders [currentCard] and forwards bridge messages.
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
  }) : _enabled = settings.enabled,
       _panelHeight = settings.panelHeight {
    _events = TavernEventBus.instance.stream.listen(_onTavernEvent);
    chatService.addListener(_onChatServiceChanged);
    presets.addListener(_onBindingChanged);
    assistants.addListener(_onBindingChanged);
    // The controller is first read during HomePage build; defer so the first
    // notify cannot run while that build is still in progress.
    scheduleMicrotask(() {
      if (!_disposed) unawaited(refresh());
    });
  }

  static const double headerHeight = 44;
  static final RegExp _suotMarker = RegExp(r'<SUOT\b', caseSensitive: false);

  final ChatService chatService;
  final TavernVariableStore store;
  final TavernMvuService mvu;
  final WorldBookProvider worldBooks;
  final AssistantProvider assistants;
  final PresetProvider presets;
  final UserProvider users;
  final TavernSettings settings;

  bool _enabled;
  bool _expanded = true;
  double _panelHeight;
  bool _disposed = false;
  bool _refreshing = false;
  bool _refreshQueued = false;
  int _stateRevision = 0;
  int _webViewRevision = 0;
  int _lastMessageCount = -1;
  String _lastVersionSignature = '';
  bool _initialized = false;

  String? _conversationId;
  TavernContext? _context;
  List<TavernCard> _cards = const <TavernCard>[];
  List<TavernFloor> _floors = const <TavernFloor>[];
  int _selectedCardIndex = 0;
  Map<String, dynamic> _state = const <String, dynamic>{};
  TavernDiagnostics _diagnostics = const TavernDiagnostics();
  final Set<String> _backfilled = <String>{};
  final List<String> _logs = <String>[];
  String _lastRefreshLog = '';
  String? _lastHintLog;

  TavernBridge? _bridge;
  Future<void> Function(String text)? _sendTextHandler;
  StreamSubscription<TavernEvent>? _events;
  Timer? _refreshTimer;
  String? _shimSource;
  Map<String, String>? _libraries;
  Map<String, String>? _styles;

  bool get enabled => _enabled;
  bool get mvuEnabled => settings.mvuEnabled;
  bool get expanded => _expanded;
  double get panelHeight => _panelHeight;
  bool get loading => _refreshing && !_initialized;
  List<TavernCard> get cards => _cards;
  int get selectedCardIndex => _selectedCardIndex;
  int get stateRevision => _stateRevision;
  int get webViewRevision => _webViewRevision;
  Map<String, dynamic> get state => _state;
  TavernDiagnostics get diagnostics => _diagnostics;
  List<String> get logs => List<String>.unmodifiable(_logs);
  TavernBridge? get bridge => _bridge;

  TavernCard? get currentCard {
    if (_cards.isEmpty) return null;
    final index = _selectedCardIndex.clamp(0, _cards.length - 1);
    return _cards[index];
  }

  /// Desktop uses a separate WebView stack; P1 ships the panel on mobile only.
  bool get supported => PlatformUtils.isMobile;

  bool get visible => supported && _enabled && _cards.isNotEmpty;

  /// Space the panel takes away from the chat list above the input bar.
  double get reservedHeight {
    if (!visible) return 0;
    return _expanded ? headerHeight + _panelHeight : headerHeight;
  }

  void attachBridge(
    TavernJsExecutor execute, {
    Future<void> Function(String text)? sendText,
  }) {
    _sendTextHandler = sendText;
    _bridge = TavernBridge(
      execute: execute,
      replaceVariables: _replaceVariables,
      setChatMessages: _setChatMessages,
      createChatMessages: _createChatMessages,
      deleteChatMessages: _deleteChatMessages,
      triggerSlash: _triggerSlash,
      sendMessage: _sendComposerMessage,
      injectPrompts: _injectPrompts,
      uninjectPrompts: _uninjectPrompts,
      replaceMvuData: _replaceMvuData,
      parseMvuMessage: _parseMvuMessage,
      log: log,
    );
    if (_state.isNotEmpty) unawaited(_bridge!.updateState(_state));
  }

  void detachBridge() {
    _bridge = null;
    _sendTextHandler = null;
  }

  Future<void> _sendComposerMessage(String text) async {
    final handler = _sendTextHandler;
    if (handler == null) {
      throw StateError('sending is unavailable in this view');
    }
    await handler(text);
  }

  Future<void> handleBridgeMessage(String message) async {
    await _bridge?.handleMessage(message);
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

  Future<void> setPanelHeight(double value) async {
    _panelHeight = value.clamp(120, 480);
    notifyListeners();
    await settings.setPanelHeight(_panelHeight);
  }

  void setExpanded(bool value) {
    if (_expanded == value) return;
    _expanded = value;
    notifyListeners();
  }

  /// Forces the embedded WebView to rebuild after a fullscreen page owned the
  /// bridge.
  void reloadWebView() {
    _webViewRevision++;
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

  void selectCard(int index) {
    if (index < 0 || index >= _cards.length || index == _selectedCardIndex) {
      return;
    }
    _selectedCardIndex = index;
    notifyListeners();
  }

  /// Builds the complete HTML document for [currentCard].
  Future<String?> buildCurrentCardHtml() async {
    final card = currentCard;
    if (card == null) return null;
    _shimSource ??= await rootBundle.loadString('assets/tavern/shim.js');
    final libraries = _libraries ??= await _loadLibraries();
    final styles = _styles ??= await _loadStyles();
    return TavernHtmlBuilder.build(
      card: card,
      state: _state,
      shim: _shimSource!,
      libraries: libraries,
      styles: styles,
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

  Future<Map<String, String>> _loadLibraries() async {
    final result = <String, String>{};
    for (final name in TavernHtmlBuilder.libraryOrder) {
      try {
        result[name] = await rootBundle.loadString('assets/tavern/$name');
      } catch (e) {
        log('[assets] failed to load $name: $e');
      }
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
    final previousConversationId = _conversationId;
    final previousCardCount = _cards.length;
    final wasFollowingLatest =
        previousConversationId != cid ||
        previousCardCount == 0 ||
        _selectedCardIndex >= previousCardCount - 1;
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
    for (var index = 0; index < selected.length; index++) {
      cards.addAll(
        TavernCardExtractor.extractFromMessage(
          _applyCardRegex(
            selected[index],
            depth: selected.length - 1 - index,
            rules: cardRegexRules,
          ),
          floorIndex: index,
        ),
      );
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
        latestAssistant != null &&
        TavernCardExtractor.extractFromMessage(latestAssistant).isNotEmpty;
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
    if (cards.isEmpty) {
      _selectedCardIndex = 0;
      _floors = const <TavernFloor>[];
      _state = const <String, dynamic>{};
      notifyListeners();
      return;
    }
    if (wasFollowingLatest && cards.length > previousCardCount) {
      _selectedCardIndex = cards.length - 1;
    } else {
      _selectedCardIndex = _selectedCardIndex.clamp(0, cards.length - 1);
    }

    final assistantId = conversation.assistantId?.trim().isNotEmpty == true
        ? conversation.assistantId!.trim()
        : (assistant?.id ?? '');
    final context = TavernContext(
      conversationId: cid,
      assistantId: assistantId,
      presetId: presetId,
    );
    _context = context;

    if (settings.mvuEnabled && _backfilled.add(cid)) {
      await _backfillMvu(context, selected);
    }

    final snapshot = await store.snapshot(context);
    final userName = users.name.trim().isEmpty ? 'User' : users.name.trim();
    final assistantLabel = (assistant?.name ?? '').trim();
    final assistantName = assistantLabel.isEmpty ? 'Assistant' : assistantLabel;
    final floors = TavernFloorMapper.build(
      messages: allMessages,
      versionSelections: conversation.versionSelections,
      userName: userName,
      assistantName: assistantName,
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
        for (final floor in floors)
          floor.toChatMessageJson(includeSwipes: true),
      ],
      'variables': snapshot.toBridgeJson(),
      'mvuEnabled': settings.mvuEnabled,
      'macros': <String, dynamic>{'user': userName, 'char': assistantName},
    };
    _stateRevision++;
    notifyListeners();
    await _bridge?.updateState(_state);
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

  Future<void> _createChatMessages(List<dynamic> messages) async {
    log('[chat.createMessages] unsupported in P1 (${messages.length} items)');
  }

  Future<void> _deleteChatMessages(List<dynamic> ids) async {
    log('[chat.deleteMessages] unsupported in P1 (${ids.length} items)');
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
    throw UnsupportedError(
      'slash command not supported yet: ${text.split(' ').first}',
    );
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
    _bridge = null;
    super.dispose();
  }
}
