import '../core/models/assistant.dart';
import '../core/models/assistant_regex.dart';

final Map<String, RegExp?> _compiledPatternCache = <String, RegExp?>{};
const int _maxCompiledPatternCacheSize = 256;

enum AssistantRegexTransformTarget {
  /// Persist-time transform. Changes stored content.
  persist,

  /// Visual-only transform. Only affects what is rendered.
  visual,

  /// Send-time transform. Only affects content sent to the model.
  send,
}

String applyAssistantRegexes(
  String input, {
  required Assistant? assistant,
  required AssistantRegexScope scope,
  required AssistantRegexTransformTarget target,
  int? depth,
}) {
  if (assistant == null) return input;
  return applyRegexRules(
    input,
    rules: assistant.regexRules,
    scope: scope,
    target: target,
    depth: depth,
  );
}

/// Applies an explicit rule set. Used when rules come from a bound preset as
/// well as from the assistant itself.
String applyRegexRules(
  String input, {
  required Iterable<AssistantRegex> rules,
  required AssistantRegexScope scope,
  required AssistantRegexTransformTarget target,
  int? depth,
}) {
  if (input.isEmpty) return input;

  String out = input;
  for (final rule in rules) {
    if (!rule.enabled) continue;
    if (!rule.scopes.contains(scope)) continue;
    if (rule.visualOnly) {
      if (target != AssistantRegexTransformTarget.visual) continue;
    } else if (rule.replaceOnly) {
      if (target != AssistantRegexTransformTarget.send) continue;
    } else {
      if (target != AssistantRegexTransformTarget.persist) continue;
    }
    if (!_matchesDepth(rule, depth)) continue;
    final pattern = rule.pattern.trim();
    if (pattern.isEmpty) continue;
    final flags = rule.flags.toLowerCase();
    final cacheKey = '$pattern\u0000$flags';
    if (!_compiledPatternCache.containsKey(cacheKey) &&
        _compiledPatternCache.length >= _maxCompiledPatternCacheSize) {
      _compiledPatternCache.clear();
    }
    final regex = _compiledPatternCache.putIfAbsent(cacheKey, () {
      try {
        return RegExp(
          pattern,
          caseSensitive: !flags.contains('i'),
          multiLine: flags.contains('m'),
          dotAll: flags.contains('s'),
          unicode: flags.contains('u'),
        );
      } catch (_) {
        return null;
      }
    });
    if (regex == null) continue;
    out = out.replaceAllMapped(regex, (match) {
      return _expandReplacement(rule.replacement, match);
    });
  }
  return out;
}

/// Missing depth means the caller cannot know the message position; rules with
/// a depth window are skipped rather than applied to every message.
bool _matchesDepth(AssistantRegex rule, int? depth) {
  if (rule.minDepth == null && rule.maxDepth == null) return true;
  if (depth == null) return false;
  if (rule.minDepth != null && depth < rule.minDepth!) return false;
  if (rule.maxDepth != null && depth > rule.maxDepth!) return false;
  return true;
}

/// Expands replacement string with capture group references ($0, $1, $2, etc.)
String _expandReplacement(String replacement, Match match) {
  // Pattern to match $0, $1, $2, ... $99
  final refPattern = RegExp(r'\$(\d{1,2})');
  return replacement.replaceAllMapped(refPattern, (m) {
    final groupIndex = int.parse(m.group(1)!);
    if (groupIndex <= match.groupCount) {
      return match.group(groupIndex) ?? '';
    }
    // Return original reference if group doesn't exist
    return m.group(0)!;
  });
}
