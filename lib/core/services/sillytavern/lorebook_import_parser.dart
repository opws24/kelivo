import 'package:uuid/uuid.dart';

import '../../models/world_book.dart';

class LorebookImportResult {
  const LorebookImportResult({
    required this.book,
    this.warnings = const <String>[],
  });

  final WorldBook book;
  final List<String> warnings;
}

LorebookImportResult? parseLorebookJson(
  Map<String, dynamic> json, {
  String? fileName,
}) {
  final rawEntries = json['entries'];
  final warnings = <String>[];
  final entries = <WorldBookEntry>[];

  if (rawEntries is Map) {
    for (final item in rawEntries.values) {
      if (item is Map) {
        entries.add(_fromNative(item.cast<String, dynamic>(), warnings));
      }
    }
  } else if (rawEntries is List) {
    final isCharacterBook = rawEntries.any(
      (item) =>
          item is Map &&
          (item.containsKey('keys') || item.containsKey('insertion_order')),
    );
    for (final item in rawEntries) {
      if (item is! Map) continue;
      final map = item.cast<String, dynamic>();
      entries.add(
        isCharacterBook ? _fromCharacterBook(map, warnings) : _fromKelivo(map),
      );
    }
  } else {
    return null;
  }

  final name = (json['name'] as String?)?.trim();
  return LorebookImportResult(
    book: WorldBook(
      id: _idOrNew(json['id']),
      name: name == null || name.isEmpty ? _fileBase(fileName) : name,
      description: (json['description'] as String?) ?? '',
      entries: entries,
    ),
    warnings: warnings,
  );
}

WorldBookEntry _fromNative(Map<String, dynamic> json, List<String> warnings) {
  _reportUnsupported(json, warnings);
  final scanDepth = _int(json['scanDepth'] ?? json['scan_depth']) ?? 4;
  return WorldBookEntry(
    id: _idOrNew(json['uid'] ?? json['id']),
    name: (json['comment'] as String?) ?? '',
    enabled: json['disable'] != true && json['enabled'] != false,
    priority: _int(json['order']) ?? 0,
    position: _position(_int(json['position']), warnings),
    content: (json['content'] as String?) ?? '',
    injectDepth: _int(json['depth']) ?? 4,
    role: _role(_int(json['role'])),
    keywords: _strings(json['key']),
    useRegex:
        json['use_regex'] == true ||
        json['useRegex'] == true ||
        json['regex'] == true,
    caseSensitive: json['caseSensitive'] == true,
    scanDepth: scanDepth.clamp(1, 200),
    constantActive: json['constant'] == true,
  );
}

WorldBookEntry _fromCharacterBook(
  Map<String, dynamic> json,
  List<String> warnings,
) {
  final extensions = json['extensions'] is Map
      ? (json['extensions'] as Map).cast<String, dynamic>()
      : const <String, dynamic>{};
  if (_strings(json['secondary_keys']).isNotEmpty) {
    warnings.add('secondary_keys is not supported');
  }
  final probability = extensions['probability'];
  if (probability is num && probability != 100) {
    warnings.add('probability is not supported');
  }
  final scanDepth = _int(extensions['scan_depth']) ?? 4;
  final position = _int(extensions['position']);
  return WorldBookEntry(
    id: _idOrNew(json['id']),
    name: (json['comment'] as String?) ?? '',
    enabled: json['enabled'] != false,
    priority: _int(json['insertion_order']) ?? 0,
    position: position != null
        ? _position(position, warnings)
        : _characterBookPosition((json['position'] as String?) ?? ''),
    content: (json['content'] as String?) ?? '',
    injectDepth: _int(extensions['depth']) ?? 4,
    role: _role(_int(extensions['role'])),
    keywords: _strings(json['keys']),
    useRegex: json['use_regex'] == true || json['useRegex'] == true,
    caseSensitive: extensions['case_sensitive'] == true,
    scanDepth: scanDepth.clamp(1, 200),
    constantActive: json['constant'] == true,
  );
}

WorldBookEntry _fromKelivo(Map<String, dynamic> json) {
  final entry = WorldBookEntry.fromJson(json);
  return entry.copyWith(id: _idOrNew(entry.id));
}

WorldBookInjectionPosition _characterBookPosition(String value) {
  switch (value.toLowerCase()) {
    case 'before_char':
      return WorldBookInjectionPosition.beforeSystemPrompt;
    case 'after_char':
    default:
      return WorldBookInjectionPosition.afterSystemPrompt;
  }
}

WorldBookInjectionPosition _position(int? value, List<String> warnings) {
  switch (value) {
    case 0:
      return WorldBookInjectionPosition.beforeSystemPrompt;
    case 1:
      return WorldBookInjectionPosition.afterSystemPrompt;
    case 2:
      return WorldBookInjectionPosition.topOfChat;
    case 3:
      return WorldBookInjectionPosition.bottomOfChat;
    case 4:
      return WorldBookInjectionPosition.atDepth;
    case 5:
    case 6:
    case 7:
      warnings.add('lorebook position $value is not supported');
      return WorldBookInjectionPosition.afterSystemPrompt;
    default:
      return WorldBookInjectionPosition.afterSystemPrompt;
  }
}

WorldBookInjectionRole _role(int? value) =>
    value == 2 ? WorldBookInjectionRole.assistant : WorldBookInjectionRole.user;

void _reportUnsupported(Map<String, dynamic> json, List<String> warnings) {
  for (final key in const ['sticky', 'cooldown', 'delay']) {
    final value = json[key];
    if (value is num && value != 0) {
      warnings.add('$key is not supported');
    }
  }
  final probability = json['probability'];
  if (probability is num && probability != 100) {
    warnings.add('probability is not supported');
  }
  final group = json['group'];
  if (group is String && group.trim().isNotEmpty) {
    warnings.add('group is not supported');
  }
  final selectiveLogic = json['selectiveLogic'];
  if (selectiveLogic is num && selectiveLogic != 0) {
    warnings.add('selectiveLogic is not supported');
  }
}

String _idOrNew(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? const Uuid().v4() : text;
}

String _fileBase(String? fileName) {
  final name = (fileName ?? '').replaceAll('\\', '/').split('/').last;
  final base = name.replaceFirst(
    RegExp(r'\.(json|settings)$', caseSensitive: false),
    '',
  );
  return base.trim().isEmpty ? 'Imported lorebook' : base.trim();
}

int? _int(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

List<String> _strings(Object? value) {
  if (value is! List) return const <String>[];
  return [
    for (final item in value)
      if (item.toString().trim().isNotEmpty) item.toString(),
  ];
}
