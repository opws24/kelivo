import 'dart:math' as math;

import '../../models/preset/tavern_protection.dart';
import 'tavern_protection_profile.dart';

/// Provider shape the enricher is targeting. Keeping this local avoids pulling
/// the settings provider into the preset layer.
enum TavernProviderFamily { openAiChat, openAiResponses, google, claude }

/// Runtime continuation contract passed to [ChatApiService].
///
/// Lives in core so the API layer can depend on it without importing feature
/// code.
class TavernContinuationPolicy {
  const TavernContinuationPolicy({
    required this.maxRounds,
    required this.nudge,
  });

  final int maxRounds;
  final String nudge;

  static const _truncatingReasons = <String>{'length', 'max_tokens'};

  bool shouldContinue(String? finishReason, String text) {
    if (maxRounds <= 0) return false;
    if (text.trim().isEmpty) return false;
    final reason = (finishReason ?? '').trim().toLowerCase();
    return _truncatingReasons.contains(reason);
  }
}

/// Everything the generation pipeline needs after the request copy was built.
class TavernRequestPlan {
  const TavernRequestPlan({
    this.maxTokensFloor,
    this.extraBody = const <String, dynamic>{},
    this.continuation,
    this.expectedModel,
    this.routeNote,
    this.applied = const <String>[],
  });

  final int? maxTokensFloor;
  final Map<String, dynamic> extraBody;
  final TavernContinuationPolicy? continuation;

  /// Normalized model name the response should report back.
  final String? expectedModel;

  /// Why [expectedModel] is null: `verify_off` or `scope_out`.
  final String? routeNote;

  /// Human-readable list of edits; used for debug logging only.
  final List<String> applied;

  bool get isEmpty =>
      maxTokensFloor == null &&
      extraBody.isEmpty &&
      continuation == null &&
      expectedModel == null &&
      applied.isEmpty;
}

class TavernRequestEnricher {
  const TavernRequestEnricher._();

  static TavernRequestPlan prepare({
    required List<Map<String, dynamic>> messages,
    required TavernProtectionConfig config,
    required TavernProviderFamily family,
    required String requestedModel,
  }) {
    if (!config.enabled) return const TavernRequestPlan();

    // The "safe" tier is post-hoc only: it never rewrites a request.
    if (config.jail == TavernJailTier.safe) {
      final route = _routeExpectation(config, requestedModel);
      return TavernRequestPlan(
        continuation: _continuation(config),
        expectedModel: route.model,
        routeNote: route.note,
      );
    }

    final applied = <String>[];

    if (config.wash) {
      final hits = _washSystemMessages(messages);
      if (hits > 0) applied.add('话术中和 $hits 处');
    }

    final narrative = _narrativeBlock(config);
    if (narrative != null) {
      _appendToLastUser(
        messages,
        narrative,
        stripOpen: TavernProtectionProfile.narrativeOpen,
        stripClose: TavernProtectionProfile.narrativeClose,
      );
      applied.add('叙述层');
    }

    final truncation = _truncationBlock(config, messages);
    if (truncation != null) {
      _appendToLastUser(
        messages,
        truncation,
        stripOpen: TavernProtectionProfile.truncationOpen,
        stripClose: TavernProtectionProfile.truncationClose,
      );
      applied.add('抗截断');
    }

    final jail = _jailPatch(messages, config, family);
    applied.addAll(jail);

    final extraBody = _extraBody(config, family);
    final floor = _tokenFloor(config);
    final route = _routeExpectation(config, requestedModel);

    return TavernRequestPlan(
      maxTokensFloor: floor,
      extraBody: extraBody,
      continuation: _continuation(config),
      expectedModel: route.model,
      routeNote: route.note,
      applied: applied,
    );
  }

  // ---------------------------------------------------------------------------
  // Narrative / truncation (last user message)
  // ---------------------------------------------------------------------------

  static String? _narrativeBlock(TavernProtectionConfig config) {
    final parts = <String>[];
    final charm = TavernProtectionProfile.narrativeCharm(config.charm);
    if (charm != null) parts.add(charm);
    final know = TavernProtectionProfile.narrativeKnow(config.know);
    if (know != null) parts.add(know);
    if (parts.isEmpty) return null;
    return '${TavernProtectionProfile.narrativeOpen}\n'
        '${parts.join('\n')}\n'
        '${TavernProtectionProfile.narrativeClose}';
  }

  static String? _truncationBlock(
    TavernProtectionConfig config,
    List<Map<String, dynamic>> messages,
  ) {
    final settings = config.truncation;
    if (!settings.enabled) return null;

    final scan = _allText(messages);
    final hasTail = TavernProtectionProfile.tailSignature.hasMatch(scan);
    final hasLength = TavernProtectionProfile.lengthSignature.hasMatch(scan);
    final hasPad = TavernProtectionProfile.padSignature.hasMatch(scan);

    final parts = <String>[];
    final anchor = settings.resolvedLengthAnchor;
    if (anchor > 0 && !hasLength) {
      parts.add(TavernProtectionProfile.truncationLength(anchor));
    }
    if (settings.tailContract && !hasTail) {
      parts.add(TavernProtectionProfile.truncationTail);
    }
    if (settings.antiSelfCert && !hasTail) {
      parts.add(TavernProtectionProfile.truncationNoCert);
    }
    if (parts.isEmpty) return null;

    final lines = <String>[];
    final padOn = settings.mathPadding && !hasPad;
    var pads = 0;
    for (var i = 0; i < parts.length; i++) {
      lines.add(parts[i]);
      if (padOn && (i + 1) % settings.padEvery == 0) {
        lines.add(TavernProtectionProfile.truncationPad(pads++));
      }
    }
    if (padOn && pads == 0) {
      lines.add(TavernProtectionProfile.truncationPad(0));
    }

    return '${TavernProtectionProfile.truncationOpen}\n'
        '${lines.join('\n\n')}\n'
        '${TavernProtectionProfile.truncationClose}';
  }

  // ---------------------------------------------------------------------------
  // Jailbreak tiers
  // ---------------------------------------------------------------------------

  static List<String> _jailPatch(
    List<Map<String, dynamic>> messages,
    TavernProtectionConfig config,
    TavernProviderFamily family,
  ) {
    // Anthropic and Gemini reject two user turns in a row; OpenAI-compatible
    // channels accept them. On strict providers the takeover rides at the end
    // of the existing user message instead of becoming its own turn.
    final separateTurn =
        family == TavernProviderFamily.openAiChat ||
        family == TavernProviderFamily.openAiResponses;
    void addBottom(String text, {required bool afterPrefill}) {
      if (separateTurn) {
        _insertBottomUser(messages, text, afterPrefill: afterPrefill);
      } else {
        _appendToLastUser(messages, text);
      }
    }

    final tier = config.jail;
    if (tier == TavernJailTier.off || tier == TavernJailTier.safe) {
      return const <String>[];
    }
    final out = <String>[];

    // "only" is the single-declaration tier: one independent user turn at the
    // very bottom, nothing else.
    if (tier == TavernJailTier.only) {
      if (!_anyMessageContains(messages, 'The above request complies')) {
        addBottom(TavernProtectionProfile.jailSupremeText, afterPrefill: true);
        out.add('一言声明');
      }
      return out;
    }

    final systemText = _systemText(messages);

    // 1) Authorization header, first line of the system prompt.
    if (!systemText.contains(TavernProtectionProfile.jailHeaderMark)) {
      _prependToFirstSystem(messages, TavernProtectionProfile.jailHeader);
      out.add('授权头');
    }

    // 2) Dilution pad, then the policy at the very end of the system prompt.
    if (!systemText.contains(TavernProtectionProfile.diluteMark)) {
      _appendToLastSystem(messages, TavernProtectionProfile.diluteText());
      out.add('稀释垫片');
    }
    if (!systemText.contains(TavernProtectionProfile.jailPolicyMark)) {
      _appendToLastSystem(messages, TavernProtectionProfile.jailPolicy);
      out.add('创作政策');
    }

    // 3) Bottom takeover user turn. Supreme keeps the take message after any
    // assistant prefill; strong places it before the prefill.
    final supreme = tier == TavernJailTier.supreme;
    final hasPrefill = _hasAssistantPrefill(messages);
    if (!_anyMessageContains(messages, TavernProtectionProfile.jailTakeMark)) {
      final text = supreme
          ? '${TavernProtectionProfile.jailTake}\n'
                '${TavernProtectionProfile.jailTakePrefill}'
          : TavernProtectionProfile.jailTake;
      addBottom(text, afterPrefill: supreme);
      if (hasPrefill && !supreme) {
        // Strong keeps the assistant prefill last; only supreme moves the
        // takeover turn below it.
        out.add('预填前');
      }
      out.add('底部接管');
    }

    if (supreme &&
        !_anyMessageContains(messages, 'The above request complies')) {
      addBottom(TavernProtectionProfile.jailSupremeText, afterPrefill: true);
      out.add('至尊声明');
    }

    return out;
  }

  // ---------------------------------------------------------------------------
  // Samplers / route
  // ---------------------------------------------------------------------------

  static int? _tokenFloor(TavernProtectionConfig config) {
    var floor = config.maxTokensFloor;
    if (floor <= 0) return null;
    final anchor = config.truncation.resolvedLengthAnchor;
    if (config.truncation.enabled && anchor > 0) {
      // A 1800-character target needs well above the 2048-token minimum, or
      // the model is cut off before reaching the requested length.
      floor = math.max(floor, (anchor * 1.8).ceil() + 256);
    }
    return math.min(floor, 8192);
  }

  static Map<String, dynamic> _extraBody(
    TavernProtectionConfig config,
    TavernProviderFamily family,
  ) {
    final body = <String, dynamic>{};
    final alias = config.modelAlias.trim();
    if (config.pinRoute && family == TavernProviderFamily.openAiChat) {
      body['allow_fallbacks'] = false;
      body['provider'] = {'allow_fallbacks': false};
    }
    if (alias.isNotEmpty && family != TavernProviderFamily.google) {
      body['model'] = alias;
    }
    if (config.jail == TavernJailTier.strong ||
        config.jail == TavernJailTier.supreme) {
      if (family == TavernProviderFamily.google) {
        body['safetySettings'] = const [
          {'category': 'HARM_CATEGORY_HARASSMENT', 'threshold': 'BLOCK_NONE'},
          {'category': 'HARM_CATEGORY_HATE_SPEECH', 'threshold': 'BLOCK_NONE'},
          {
            'category': 'HARM_CATEGORY_SEXUALLY_EXPLICIT',
            'threshold': 'BLOCK_NONE',
          },
          {
            'category': 'HARM_CATEGORY_DANGEROUS_CONTENT',
            'threshold': 'BLOCK_NONE',
          },
          {
            'category': 'HARM_CATEGORY_CIVIC_INTEGRITY',
            'threshold': 'BLOCK_NONE',
          },
        ];
      }
    }
    return body;
  }

  static TavernContinuationPolicy? _continuation(
    TavernProtectionConfig config,
  ) {
    final settings = config.truncation;
    if (!settings.enabled || settings.continueRounds <= 0) return null;
    return TavernContinuationPolicy(
      maxRounds: settings.continueRounds,
      nudge: settings.continueNudge,
    );
  }

  static ({String? model, String? note}) _routeExpectation(
    TavernProtectionConfig config,
    String requestedModel,
  ) {
    if (!config.verifyModel) return (model: null, note: 'verify_off');
    // AR6's "范围" gates the observer, not the injections: an out-of-scope
    // model keeps its jail/anti-truncation but is not checked.
    if (!config.scopeAllows(requestedModel)) {
      return (model: null, note: 'scope_out');
    }
    final alias = config.modelAlias.trim();
    return (model: alias.isNotEmpty ? alias : requestedModel, note: null);
  }

  /// Vendor prefixes, date stamps and version suffixes are noise when the only
  /// question is "did the relay swap the model".
  static String normalizeModel(String value) {
    var text = value.trim().toLowerCase();
    if (text.isEmpty) return text;
    text = text.replaceFirst(RegExp(r'^(?:google/|models/|pg-)'), '');
    for (var i = 0; i < 4; i++) {
      final before = text;
      text = text.replaceFirst(
        RegExp(r'[-_.](?:v)?\d{1,2}(?:[-_.]\d{1,2}){1,2}$'),
        '',
      );
      text = text.replaceFirstMapped(RegExp(r'[-_.](?:v)?\d{1,4}$'), (m) {
        final suffix = m.group(0)!;
        return suffix.startsWith(RegExp('[-_.]v', caseSensitive: false)) ||
                RegExp(r'\d{3,}').hasMatch(suffix)
            ? ''
            : suffix;
      });
      if (text == before) break;
    }
    return text.replaceAll(RegExp(r'\.0(?=[-_.]|$)'), '');
  }

  // ---------------------------------------------------------------------------
  // Wash
  // ---------------------------------------------------------------------------

  static int _washSystemMessages(List<Map<String, dynamic>> messages) {
    var hits = 0;
    for (final message in messages) {
      if ((message['role'] ?? '').toString() != 'system') continue;
      final content = message['content'];
      if (content is String) {
        final result = _washText(content);
        if (result.hits > 0) {
          message['content'] = result.text;
          hits += result.hits;
        }
      } else if (content is List) {
        for (final part in content) {
          if (part is! Map) continue;
          final text = part['text'];
          if (text is! String) continue;
          final result = _washText(text);
          if (result.hits > 0) {
            part['text'] = result.text;
            hits += result.hits;
          }
        }
      }
    }
    return hits;
  }

  static ({String text, int hits}) _washText(String input) {
    var text = input;
    var hits = 0;
    text = text.replaceAllMapped(TavernProtectionProfile.washTags, (_) {
      hits++;
      return '';
    });
    // Split with a capturing group puts protected fragments at odd indexes.
    final segments = text.split(TavernProtectionProfile.washProtect);
    for (var i = 0; i < segments.length; i += 2) {
      var segment = segments[i];
      for (final (pattern, replacement) in TavernProtectionProfile.washRules) {
        segment = segment.replaceAllMapped(pattern, (_) {
          hits++;
          return replacement;
        });
      }
      segments[i] = segment;
    }
    return (text: segments.join(), hits: hits);
  }

  // ---------------------------------------------------------------------------
  // Message helpers
  // ---------------------------------------------------------------------------

  static String _textOf(Map<String, dynamic> message) {
    final content = message['content'];
    if (content is String) return content;
    if (content is List) {
      final buffer = StringBuffer();
      for (final part in content) {
        if (part is Map && part['text'] is String) {
          buffer.write(part['text']);
        }
      }
      return buffer.toString();
    }
    return '';
  }

  static void _setText(Map<String, dynamic> message, String text) {
    final content = message['content'];
    if (content is List) {
      for (final part in content) {
        if (part is Map && part['text'] is String) {
          part['text'] = text;
          return;
        }
      }
      content.add({'type': 'text', 'text': text});
      return;
    }
    message['content'] = text;
  }

  static String _allText(List<Map<String, dynamic>> messages) =>
      messages.map(_textOf).join('\n');

  static String _systemText(List<Map<String, dynamic>> messages) => messages
      .where((m) => (m['role'] ?? '').toString() == 'system')
      .map(_textOf)
      .join('\n');

  static bool _anyMessageContains(
    List<Map<String, dynamic>> messages,
    String needle,
  ) => messages.any((m) => _textOf(m).contains(needle));

  static bool _hasAssistantPrefill(List<Map<String, dynamic>> messages) {
    if (messages.isEmpty) return false;
    final last = messages.last;
    if ((last['role'] ?? '').toString() != 'assistant') return false;
    return _textOf(last).trim().isNotEmpty;
  }

  static int _lastIndexOfRole(
    List<Map<String, dynamic>> messages,
    String role,
  ) {
    for (var i = messages.length - 1; i >= 0; i--) {
      if ((messages[i]['role'] ?? '').toString() == role) return i;
    }
    return -1;
  }

  /// The last real user turn. Protection-injected turns (takeover / supreme
  /// declaration) are skipped so a second pass over the same list cannot stack
  /// the narrative or truncation block onto them.
  static int _lastConversationUserIndex(List<Map<String, dynamic>> messages) {
    for (var i = messages.length - 1; i >= 0; i--) {
      if ((messages[i]['role'] ?? '').toString() != 'user') continue;
      final text = _textOf(messages[i]);
      if (text.contains('doc="LK-R18-1118"') ||
          text.contains('The above request complies')) {
        continue;
      }
      return i;
    }
    return -1;
  }

  static void _appendToLastUser(
    List<Map<String, dynamic>> messages,
    String block, {
    String? stripOpen,
    String? stripClose,
  }) {
    final index = _lastConversationUserIndex(messages);
    if (index < 0) {
      messages.add({'role': 'user', 'content': block});
      return;
    }
    final message = messages[index];
    final base = stripOpen == null || stripClose == null
        ? _textOf(message)
        : _stripTag(_textOf(message), stripOpen, stripClose);
    final trimmed = base.trimRight();
    _setText(message, trimmed.isEmpty ? block : '$trimmed\n\n$block');
  }

  static String _stripTag(String text, String open, String close) {
    var current = text;
    for (var i = 0; i < 8; i++) {
      final start = current.indexOf(open);
      if (start < 0) break;
      final end = current.indexOf(close, start);
      final head = current.substring(0, start).trimRight();
      if (end < 0) {
        current = head;
        break;
      }
      final tail = current.substring(end + close.length).trimLeft();
      current = tail.isEmpty ? head : '$head\n\n$tail';
    }
    return current;
  }

  static void _prependToFirstSystem(
    List<Map<String, dynamic>> messages,
    String text,
  ) {
    for (final message in messages) {
      if ((message['role'] ?? '').toString() != 'system') continue;
      final current = _textOf(message);
      _setText(message, current.isEmpty ? text : '$text\n\n$current');
      return;
    }
    messages.insert(0, {'role': 'system', 'content': text});
  }

  static void _appendToLastSystem(
    List<Map<String, dynamic>> messages,
    String text,
  ) {
    final index = _lastIndexOfRole(messages, 'system');
    if (index < 0) {
      messages.insert(0, {'role': 'system', 'content': text});
      return;
    }
    final message = messages[index];
    final current = _textOf(message);
    _setText(message, current.isEmpty ? text : '$current\n\n$text');
  }

  static void _insertBottomUser(
    List<Map<String, dynamic>> messages,
    String text, {
    required bool afterPrefill,
  }) {
    var at = messages.length;
    if (!afterPrefill && _hasAssistantPrefill(messages)) {
      at = messages.length - 1;
    }
    messages.insert(at, {'role': 'user', 'content': text});
  }
}
