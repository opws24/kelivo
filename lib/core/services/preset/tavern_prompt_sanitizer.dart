/// Removes TavernHelper / SPreset control tokens from rendered preset text.
///
/// Those tokens are instructions for the plugin's JavaScript, which Hearth
/// never runs. Sent verbatim they are pure noise: the `menu:` markers alone
/// cost a few hundred characters across an imported preset, and a block that
/// only carries markers would otherwise survive as an empty system message.
class TavernPromptSanitizer {
  const TavernPromptSanitizer._();

  /// `<<<|catgodml|menu:...>>>` / `<<<|catgodml|registerThinkingStep:...>>>`.
  /// Non-greedy because the marker payload itself may contain `<tag>` text.
  static final RegExp _catgodToken = RegExp(r'<<<\|catgodml\|[\s\S]*?>>>');

  /// TavernHelper wiring tokens that only the plugin understands. `{{trim}}`,
  /// `{{// ...}}` and other real macros are handled by the macro renderer
  /// before this runs, so they are not repeated here.
  static const List<String> _inertTokens = <String>[
    '<run_tool_replacement>',
    '<|sep|>',
    '<|merge|>',
  ];

  static String sanitize(String input) {
    if (input.isEmpty) return input;
    var text = input.replaceAll(_catgodToken, '');
    for (final token in _inertTokens) {
      text = text.replaceAll(token, '');
    }
    // Markers usually sit on their own line; drop the blank lines they leave
    // behind so a sanitized block does not open with a run of newlines.
    final kept = <String>[];
    for (final line in text.split('\n')) {
      if (line.trim().isEmpty && kept.isNotEmpty && kept.last.trim().isEmpty) {
        continue;
      }
      kept.add(line);
    }
    return kept.join('\n').trim();
  }
}
