class CharacterCard {
  CharacterCard({
    this.name = '',
    this.description = '',
    this.personality = '',
    this.scenario = '',
    this.firstMes = '',
    this.mesExample = '',
    this.creatorNotes = '',
    this.systemPrompt = '',
    this.postHistoryInstructions = '',
    this.alternateGreetings = const <String>[],
    this.tags = const <String>[],
    this.creator = '',
    this.characterVersion = '',
    this.extensions = const <String, dynamic>{},
    this.characterBook,
    this.raw = const <String, dynamic>{},
    this.spec = '',
    this.specVersion = '',
  });

  final String name;
  final String description;
  final String personality;
  final String scenario;
  final String firstMes;
  final String mesExample;
  final String creatorNotes;
  final String systemPrompt;
  final String postHistoryInstructions;
  final List<String> alternateGreetings;
  final List<String> tags;
  final String creator;
  final String characterVersion;
  final Map<String, dynamic> extensions;
  final Map<String, dynamic>? characterBook;
  final Map<String, dynamic> raw;
  final String spec;
  final String specVersion;

  Map<String, dynamic>? get depthPrompt {
    final value = extensions['depth_prompt'];
    return value is Map ? value.cast<String, dynamic>() : null;
  }

  List<Map<String, dynamic>> get regexScripts {
    final value = extensions['regex_scripts'];
    if (value is! List) return const <Map<String, dynamic>>[];
    return [
      for (final item in value)
        if (item is Map) item.cast<String, dynamic>(),
    ];
  }

  CharacterCard copyWith({
    String? name,
    String? description,
    String? personality,
    String? scenario,
    String? firstMes,
    String? mesExample,
    String? creatorNotes,
    String? systemPrompt,
    String? postHistoryInstructions,
    List<String>? alternateGreetings,
    List<String>? tags,
    String? creator,
    String? characterVersion,
    Map<String, dynamic>? extensions,
    Map<String, dynamic>? characterBook,
    Map<String, dynamic>? raw,
    String? spec,
    String? specVersion,
  }) {
    return CharacterCard(
      name: name ?? this.name,
      description: description ?? this.description,
      personality: personality ?? this.personality,
      scenario: scenario ?? this.scenario,
      firstMes: firstMes ?? this.firstMes,
      mesExample: mesExample ?? this.mesExample,
      creatorNotes: creatorNotes ?? this.creatorNotes,
      systemPrompt: systemPrompt ?? this.systemPrompt,
      postHistoryInstructions:
          postHistoryInstructions ?? this.postHistoryInstructions,
      alternateGreetings: alternateGreetings ?? this.alternateGreetings,
      tags: tags ?? this.tags,
      creator: creator ?? this.creator,
      characterVersion: characterVersion ?? this.characterVersion,
      extensions: extensions ?? this.extensions,
      characterBook: characterBook ?? this.characterBook,
      raw: raw ?? this.raw,
      spec: spec ?? this.spec,
      specVersion: specVersion ?? this.specVersion,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'description': description,
    'personality': personality,
    'scenario': scenario,
    'firstMes': firstMes,
    'mesExample': mesExample,
    'creatorNotes': creatorNotes,
    'systemPrompt': systemPrompt,
    'postHistoryInstructions': postHistoryInstructions,
    'alternateGreetings': alternateGreetings,
    'tags': tags,
    'creator': creator,
    'characterVersion': characterVersion,
    'extensions': extensions,
    if (characterBook != null) 'characterBook': characterBook,
    'raw': raw,
    'spec': spec,
    'specVersion': specVersion,
  };

  static CharacterCard fromJson(Map<String, dynamic> json) {
    List<String> strings(Object? value) => value is List
        ? [for (final item in value) item.toString()]
        : const <String>[];
    return CharacterCard(
      name: (json['name'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      personality: (json['personality'] as String?) ?? '',
      scenario: (json['scenario'] as String?) ?? '',
      firstMes: (json['firstMes'] as String?) ?? '',
      mesExample: (json['mesExample'] as String?) ?? '',
      creatorNotes: (json['creatorNotes'] as String?) ?? '',
      systemPrompt: (json['systemPrompt'] as String?) ?? '',
      postHistoryInstructions:
          (json['postHistoryInstructions'] as String?) ?? '',
      alternateGreetings: strings(json['alternateGreetings']),
      tags: strings(json['tags']),
      creator: (json['creator'] as String?) ?? '',
      characterVersion: (json['characterVersion'] as String?) ?? '',
      extensions:
          (json['extensions'] as Map?)?.cast<String, dynamic>() ??
          const <String, dynamic>{},
      characterBook: (json['characterBook'] as Map?)?.cast<String, dynamic>(),
      raw:
          (json['raw'] as Map?)?.cast<String, dynamic>() ??
          const <String, dynamic>{},
      spec: (json['spec'] as String?) ?? '',
      specVersion: (json['specVersion'] as String?) ?? '',
    );
  }
}
