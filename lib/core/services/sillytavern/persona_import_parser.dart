class StPersona {
  const StPersona({
    required this.name,
    this.avatarFile = '',
    this.description = '',
    this.position = 0,
    this.depth = 2,
    this.role = 0,
    this.title = '',
  });

  final String name;
  final String avatarFile;
  final String description;
  final int position;
  final int depth;
  final int role;
  final String title;
}

class PersonaImportResult {
  const PersonaImportResult({required this.personas, this.activeAvatarFile});

  final List<StPersona> personas;
  final String? activeAvatarFile;
}

PersonaImportResult? parsePersonaSettingsJson(Map<String, dynamic> json) {
  final powerUser = json['power_user'] is Map
      ? (json['power_user'] as Map).cast<String, dynamic>()
      : json;
  final personas = powerUser['personas'];
  final descriptions = powerUser['persona_descriptions'];
  final active = (json['user_avatar'] ?? powerUser['default_persona'])
      ?.toString();

  if (personas is Map && personas.isNotEmpty) {
    final result = <StPersona>[];
    for (final entry in personas.entries) {
      final name = entry.value?.toString().trim() ?? '';
      if (name.isEmpty) continue;
      final avatarFile = entry.key.toString();
      final rawDescription = descriptions is Map
          ? descriptions[avatarFile]
          : null;
      final description = rawDescription is Map
          ? rawDescription.cast<String, dynamic>()
          : const <String, dynamic>{};
      result.add(
        StPersona(
          name: name,
          avatarFile: avatarFile,
          description: (description['description'] as String?) ?? '',
          position: _int(description['position']) ?? 0,
          depth: _int(description['depth']) ?? 2,
          role: _int(description['role']) ?? 0,
          title: (description['title'] as String?) ?? '',
        ),
      );
    }
    if (result.isEmpty) return null;
    return PersonaImportResult(personas: result, activeAvatarFile: active);
  }

  final name = (json['name'] ?? powerUser['name'])?.toString().trim() ?? '';
  final description =
      (json['description'] ?? powerUser['description'])?.toString() ?? '';
  if (name.isEmpty || description.trim().isEmpty) return null;
  return PersonaImportResult(
    personas: [
      StPersona(
        name: name,
        description: description,
        position: _int(json['position']) ?? 0,
        depth: _int(json['depth']) ?? 2,
        role: _int(json['role']) ?? 0,
      ),
    ],
  );
}

int? _int(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}
