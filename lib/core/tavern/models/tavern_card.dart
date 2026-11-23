import '../../models/chat_message.dart';

/// One message split into the text the chat should show and the cards that
/// replace the fenced HTML blocks.
class TavernCardDisplay {
  const TavernCardDisplay({required this.text, required this.cards});

  final String text;
  final List<TavernCard> cards;

  bool get hasCards => cards.isNotEmpty;
}

/// One rendered frontend card found inside a chat message.
class TavernCard {
  const TavernCard({
    required this.messageId,
    required this.floorIndex,
    required this.html,
    required this.title,
    required this.blockIndex,
    required this.language,
  });

  final String messageId;
  final int floorIndex;
  final String html;
  final String title;
  final int blockIndex;
  final String language;

  String get key => '$messageId#$blockIndex';
}

class TavernCardExtractor {
  const TavernCardExtractor._();

  static const Set<String> _htmlLanguages = <String>{
    'html',
    'htm',
    'rawhtml',
    'raw_html',
  };

  static List<TavernCard> extractFromMessage(
    ChatMessage message, {
    int floorIndex = 0,
  }) {
    return extractDisplay(
      message.content,
      messageId: message.id,
      floorIndex: floorIndex,
    ).cards;
  }

  /// Extracts cards and returns the remaining text in one pass.
  ///
  /// The remaining text keeps every non-card fence verbatim; only the blocks
  /// that become live cards disappear from the chat bubble.
  static TavernCardDisplay extractDisplay(
    String content, {
    String messageId = '',
    int floorIndex = 0,
  }) {
    // A regex replacement can glue a fence to the prose before it
    // ("正文。```\n<!DOCTYPE …"), and the model often leaves text right after
    // the closing fence. Both cases hide the whole document from the fence
    // parser, so the card would stay a raw code block. Put the markers on
    // their own lines first.
    final lines = _normalizeFences(content).split('\n');
    final blocks = _fencedBlocks(lines);
    final cards = <TavernCard>[];
    final cardRanges = <(int, int)>[];

    for (final block in blocks) {
      final language = block.language.toLowerCase();
      final html = block.content;
      final isHtml =
          _htmlLanguages.contains(language) ||
          (html.contains('<body') &&
              html.contains('</body>') &&
              language.isEmpty);
      if (!isHtml) continue;
      if (!html.contains('<body') || !html.contains('</body>')) continue;
      cards.add(
        TavernCard(
          messageId: messageId,
          floorIndex: floorIndex,
          html: html,
          title: _titleOf(html),
          blockIndex: block.index,
          language: language,
        ),
      );
      cardRanges.add((block.startLine, block.endLine));
    }

    if (cardRanges.isEmpty) {
      return TavernCardDisplay(text: content.trim(), cards: cards);
    }

    final kept = <String>[];
    var cursor = 0;
    for (final (start, end) in cardRanges) {
      kept.addAll(lines.sublist(cursor, start));
      cursor = end + 1;
    }
    if (cursor < lines.length) kept.addAll(lines.sublist(cursor));
    return TavernCardDisplay(text: kept.join('\n').trim(), cards: cards);
  }

  /// Text with card blocks removed, for display and height estimation.
  static String stripCardBlocks(String content) {
    if (!_mightContainFence(content)) return content;
    return extractDisplay(content).text;
  }

  static String _titleOf(String html) {
    for (final pattern in <RegExp>[
      RegExp(r'<title[^>]*>([\s\S]*?)</title>', caseSensitive: false),
      RegExp(r'<h1[^>]*>([\s\S]*?)</h1>', caseSensitive: false),
      RegExp(r'<h2[^>]*>([\s\S]*?)</h2>', caseSensitive: false),
    ]) {
      final match = pattern.firstMatch(html);
      if (match == null) continue;
      final text = match
          .group(1)!
          .replaceAll(RegExp(r'<[^>]+>'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      if (text.isNotEmpty) return text;
    }
    return '前端界面';
  }

  static final RegExp _inlineOpeningFence = RegExp(r'(?<=\S)(`{3,}|~{3,})');

  /// A closing fence swallowed by the following CJK prose. Language tags are
  /// ASCII (`html`), so they are never caught by this one.
  static final RegExp _trailingProseFence = RegExp(
    r'(`{3,}|~{3,})(?=[　-〿一-鿿＀-￯])',
  );

  static String _normalizeFences(String content) {
    if (!_mightContainFence(content)) return content;
    return content
        .replaceAllMapped(_inlineOpeningFence, (match) => '\n${match[1]}')
        .replaceAllMapped(_trailingProseFence, (match) => '${match[1]}\n');
  }

  static bool _mightContainFence(String content) =>
      content.contains('`') || content.contains('~');

  static List<_FencedBlock> _fencedBlocks(List<String> lines) {
    final blocks = <_FencedBlock>[];
    var index = 0;
    var blockIndex = 0;
    while (index < lines.length) {
      final line = lines[index];
      final match = RegExp(r'^(\s*)(`{3,}|~{3,})(.*)$').firstMatch(line);
      if (match == null) {
        index++;
        continue;
      }
      final fence = match.group(2)!;
      final marker = fence[0];
      final length = fence.length;
      final language = match.group(3)!.trim();
      final buffer = StringBuffer();
      var cursor = index + 1;
      var closed = false;
      while (cursor < lines.length) {
        final candidate = lines[cursor];
        final closing = RegExp(
          '^\\s*${RegExp.escape(marker)}{$length,}\\s*\$',
        ).hasMatch(candidate);
        if (closing) {
          closed = true;
          break;
        }
        if (buffer.isNotEmpty) buffer.write('\n');
        buffer.write(candidate);
        cursor++;
      }
      if (closed) {
        blocks.add(
          _FencedBlock(
            language: language,
            content: buffer.toString(),
            startLine: index,
            endLine: cursor,
            index: blockIndex,
          ),
        );
        blockIndex++;
        index = cursor + 1;
      } else {
        // Streaming/incomplete fence: do not render a partial card.
        index++;
      }
    }
    return blocks;
  }
}

class _FencedBlock {
  const _FencedBlock({
    required this.language,
    required this.content,
    required this.startLine,
    required this.endLine,
    required this.index,
  });

  final String language;
  final String content;
  final int startLine;
  final int endLine;
  final int index;
}
