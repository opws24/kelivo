import '../../models/chat_message.dart';
import '../services/tavern_variable_store.dart';

/// One TavernHelper floor: the selected version of one message group.
class TavernFloor {
  const TavernFloor({
    required this.index,
    required this.messageId,
    required this.groupId,
    required this.version,
    required this.role,
    required this.name,
    required this.content,
    required this.variables,
    required this.isHidden,
    required this.swipes,
    required this.swipeId,
  });

  final int index;
  final String messageId;
  final String groupId;
  final int version;
  final String role;
  final String name;
  final String content;
  final Map<String, dynamic> variables;
  final bool isHidden;

  /// All versions' text, lowest version first.
  final List<String> swipes;
  final int swipeId;

  Map<String, dynamic> toChatMessageJson({bool includeSwipes = false}) {
    final base = <String, dynamic>{
      'message_id': index,
      'name': name,
      'role': role,
      'is_hidden': isHidden,
      'message': content,
      'data': variables,
      'extra': <String, dynamic>{},
    };
    if (!includeSwipes) return base;
    final swipesData = <Map<String, dynamic>>[
      for (var i = 0; i < swipes.length; i++)
        i == swipeId ? variables : const <String, dynamic>{},
    ];
    return <String, dynamic>{
      ...base,
      'swipe_id': swipeId,
      'swipes': swipes,
      'swipes_data': swipesData,
      'swipes_info': [for (final _ in swipes) <String, dynamic>{}],
    };
  }
}

class TavernFloorMapper {
  const TavernFloorMapper._();

  /// Builds floors from a conversation's message rows. [messages] may include
  /// every version; the selected version comes from [versionSelections].
  static List<TavernFloor> build({
    required List<ChatMessage> messages,
    required Map<String, int> versionSelections,
    String userName = 'User',
    String assistantName = 'Assistant',
    String Function(String content)? contentTransform,
  }) {
    final transform = contentTransform ?? (content) => content;
    if (messages.isEmpty) return const <TavernFloor>[];
    final byGroup = <String, List<ChatMessage>>{};
    final order = <String>[];
    for (final message in messages) {
      final groupId = message.groupId ?? message.id;
      if (!byGroup.containsKey(groupId)) order.add(groupId);
      byGroup.putIfAbsent(groupId, () => <ChatMessage>[]).add(message);
    }

    final selected = <ChatMessage>[];
    for (final groupId in order) {
      final versions = byGroup[groupId]!;
      final wanted = versionSelections[groupId];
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

    final floors = <TavernFloor>[];
    var carried = const <String, dynamic>{};
    for (var index = 0; index < selected.length; index++) {
      final message = selected[index];
      final versions = byGroup[message.groupId ?? message.id]!
        ..sort((a, b) => a.version.compareTo(b.version));
      final own = _variables(message);
      final variables = own.isNotEmpty ? own : carried;
      if (variables.isNotEmpty) carried = variables;
      final selectedVersionIndex = versions.indexWhere(
        (version) => version.id == message.id,
      );
      floors.add(
        TavernFloor(
          index: index,
          messageId: message.id,
          groupId: message.groupId ?? message.id,
          version: message.version,
          role: message.role,
          name: message.role == 'user' ? userName : assistantName,
          content: transform(message.content),
          variables: variables,
          isHidden: message.extras['tavern.hidden'] == true,
          swipes: [for (final version in versions) transform(version.content)],
          swipeId: selectedVersionIndex < 0 ? 0 : selectedVersionIndex,
        ),
      );
    }
    return floors;
  }

  /// Resolves TavernHelper's range syntax: `n`, `-n`, `'a-b'`,
  /// `'0-{{lastMessageId}}'`. Returns inclusive bounds or null when empty.
  static (int, int)? resolveRange(Object? range, int lastIndex) {
    if (lastIndex < 0) return null;
    var raw = range?.toString().trim() ?? '';
    if (raw.isEmpty) return null;
    raw = raw.replaceAll('{{lastMessageId}}', '$lastIndex');
    raw = raw.replaceAll('{{last_message_id}}', '$lastIndex');

    int? resolve(String token) {
      final value = int.tryParse(token.trim());
      if (value == null) return null;
      if (value < 0) return lastIndex + 1 + value;
      return value;
    }

    final dash = raw.indexOf('-', 1);
    if (dash > 0) {
      final start = resolve(raw.substring(0, dash));
      final end = resolve(raw.substring(dash + 1));
      if (start == null || end == null) return null;
      return (start, end);
    }
    final single = resolve(raw);
    if (single == null) return null;
    return (single, single);
  }

  static List<TavernFloor> selectRange(
    List<TavernFloor> floors,
    Object? range, {
    String role = 'all',
    String hideState = 'all',
  }) {
    final bounds = resolveRange(range, floors.length - 1);
    if (bounds == null) return const <TavernFloor>[];
    final (start, end) = bounds;
    final from = start < 0 ? 0 : start;
    final to = end >= floors.length ? floors.length - 1 : end;
    if (from > to) return const <TavernFloor>[];
    return [
      for (var index = from; index <= to; index++)
        if ((role == 'all' || floors[index].role == role) &&
            (hideState == 'all' ||
                (hideState == 'hidden' && floors[index].isHidden) ||
                (hideState == 'unhidden' && !floors[index].isHidden)))
          floors[index],
    ];
  }

  static Map<String, dynamic> _variables(ChatMessage message) {
    final raw = message.extras[TavernVariableStore.chatExtrasKey];
    if (raw is Map) return raw.cast<String, dynamic>();
    return const <String, dynamic>{};
  }
}
