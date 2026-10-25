import '../../models/chat_message.dart';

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
    final cards = <TavernCard>[];
    final blocks = _fencedBlocks(message.content);
    var blockIndex = 0;
    for (final block in blocks) {
      final language = block.language.toLowerCase();
      final html = block.content;
      final isHtml =
          _htmlLanguages.contains(language) ||
          (html.contains('<body') &&
              html.contains('</body>') &&
              language.isEmpty);
      if (!isHtml) {
        blockIndex++;
        continue;
      }
      if (!html.contains('<body') || !html.contains('</body>')) {
        blockIndex++;
        continue;
      }
      cards.add(
        TavernCard(
          messageId: message.id,
          floorIndex: floorIndex,
          html: html,
          title: _titleOf(html),
          blockIndex: blockIndex,
          language: language,
        ),
      );
      blockIndex++;
    }
    return cards;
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

  static List<_FencedBlock> _fencedBlocks(String content) {
    final lines = content.split('\n');
    final blocks = <_FencedBlock>[];
    var index = 0;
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
          _FencedBlock(language: language, content: buffer.toString()),
        );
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
  const _FencedBlock({required this.language, required this.content});

  final String language;
  final String content;
}
