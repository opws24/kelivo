class PresetContextTemplate {
  const PresetContextTemplate({
    this.name = '',
    this.storyString = '',
    this.chatStart = '',
    this.exampleSeparator = '',
    this.storyStringPosition = 0,
    this.storyStringDepth = 1,
    this.storyStringRole = 0,
    this.namesBehavior,
  });

  final String name;
  final String storyString;
  final String chatStart;
  final String exampleSeparator;
  final int storyStringPosition;
  final int storyStringDepth;
  final int storyStringRole;
  final String? namesBehavior;

  Map<String, dynamic> toJson() => {
    'name': name,
    'storyString': storyString,
    'chatStart': chatStart,
    'exampleSeparator': exampleSeparator,
    'storyStringPosition': storyStringPosition,
    'storyStringDepth': storyStringDepth,
    'storyStringRole': storyStringRole,
    if (namesBehavior != null) 'namesBehavior': namesBehavior,
  };

  static PresetContextTemplate fromJson(Map<String, dynamic> json) {
    return PresetContextTemplate(
      name: (json['name'] as String?) ?? '',
      storyString: (json['storyString'] as String?) ?? '',
      chatStart: (json['chatStart'] as String?) ?? '',
      exampleSeparator: (json['exampleSeparator'] as String?) ?? '',
      storyStringPosition: (json['storyStringPosition'] as num?)?.toInt() ?? 0,
      storyStringDepth: (json['storyStringDepth'] as num?)?.toInt() ?? 1,
      storyStringRole: (json['storyStringRole'] as num?)?.toInt() ?? 0,
      namesBehavior: json['namesBehavior'] as String?,
    );
  }
}

class PresetInstructTemplate {
  const PresetInstructTemplate({
    this.name = '',
    this.inputSequence = '',
    this.outputSequence = '',
    this.systemSequence = '',
    this.firstInputSequence = '',
    this.firstOutputSequence = '',
    this.lastInputSequence = '',
    this.lastOutputSequence = '',
    this.lastSystemSequence = '',
    this.inputSuffix = '',
    this.outputSuffix = '',
    this.systemSuffix = '',
    this.stopSequence = '',
    this.wrap = false,
    this.macro = false,
    this.namesBehavior,
    this.activationRegex = '',
    this.userAlignmentMessage = '',
    this.systemSameAsUser = false,
    this.sequencesAsStopStrings = false,
    this.storyStringPrefix = '',
    this.storyStringSuffix = '',
  });

  final String name;
  final String inputSequence;
  final String outputSequence;
  final String systemSequence;
  final String firstInputSequence;
  final String firstOutputSequence;
  final String lastInputSequence;
  final String lastOutputSequence;
  final String lastSystemSequence;
  final String inputSuffix;
  final String outputSuffix;
  final String systemSuffix;
  final String stopSequence;
  final bool wrap;
  final bool macro;
  final String? namesBehavior;
  final String activationRegex;
  final String userAlignmentMessage;
  final bool systemSameAsUser;
  final bool sequencesAsStopStrings;
  final String storyStringPrefix;
  final String storyStringSuffix;

  Map<String, dynamic> toJson() => {
    'name': name,
    'inputSequence': inputSequence,
    'outputSequence': outputSequence,
    'systemSequence': systemSequence,
    'firstInputSequence': firstInputSequence,
    'firstOutputSequence': firstOutputSequence,
    'lastInputSequence': lastInputSequence,
    'lastOutputSequence': lastOutputSequence,
    'lastSystemSequence': lastSystemSequence,
    'inputSuffix': inputSuffix,
    'outputSuffix': outputSuffix,
    'systemSuffix': systemSuffix,
    'stopSequence': stopSequence,
    'wrap': wrap,
    'macro': macro,
    if (namesBehavior != null) 'namesBehavior': namesBehavior,
    'activationRegex': activationRegex,
    'userAlignmentMessage': userAlignmentMessage,
    'systemSameAsUser': systemSameAsUser,
    'sequencesAsStopStrings': sequencesAsStopStrings,
    'storyStringPrefix': storyStringPrefix,
    'storyStringSuffix': storyStringSuffix,
  };

  static PresetInstructTemplate fromJson(Map<String, dynamic> json) {
    String text(String key) => (json[key] as String?) ?? '';
    bool flag(String key) => json[key] as bool? ?? false;
    return PresetInstructTemplate(
      name: text('name'),
      inputSequence: text('inputSequence'),
      outputSequence: text('outputSequence'),
      systemSequence: text('systemSequence'),
      firstInputSequence: text('firstInputSequence'),
      firstOutputSequence: text('firstOutputSequence'),
      lastInputSequence: text('lastInputSequence'),
      lastOutputSequence: text('lastOutputSequence'),
      lastSystemSequence: text('lastSystemSequence'),
      inputSuffix: text('inputSuffix'),
      outputSuffix: text('outputSuffix'),
      systemSuffix: text('systemSuffix'),
      stopSequence: text('stopSequence'),
      wrap: flag('wrap'),
      macro: flag('macro'),
      namesBehavior: json['namesBehavior'] as String?,
      activationRegex: text('activationRegex'),
      userAlignmentMessage: text('userAlignmentMessage'),
      systemSameAsUser: flag('systemSameAsUser'),
      sequencesAsStopStrings: flag('sequencesAsStopStrings'),
      storyStringPrefix: text('storyStringPrefix'),
      storyStringSuffix: text('storyStringSuffix'),
    );
  }
}

class PresetSysprompt {
  const PresetSysprompt({
    this.name = '',
    this.content = '',
    this.postHistory = '',
  });

  final String name;
  final String content;
  final String postHistory;

  Map<String, dynamic> toJson() => {
    'name': name,
    'content': content,
    'postHistory': postHistory,
  };

  static PresetSysprompt fromJson(Map<String, dynamic> json) {
    return PresetSysprompt(
      name: (json['name'] as String?) ?? '',
      content: (json['content'] as String?) ?? '',
      postHistory: (json['postHistory'] as String?) ?? '',
    );
  }
}

class PresetReasoning {
  const PresetReasoning({
    this.name = '',
    this.prefix = '',
    this.suffix = '',
    this.separator = '',
  });

  final String name;
  final String prefix;
  final String suffix;
  final String separator;

  Map<String, dynamic> toJson() => {
    'name': name,
    'prefix': prefix,
    'suffix': suffix,
    'separator': separator,
  };

  static PresetReasoning fromJson(Map<String, dynamic> json) {
    return PresetReasoning(
      name: (json['name'] as String?) ?? '',
      prefix: (json['prefix'] as String?) ?? '',
      suffix: (json['suffix'] as String?) ?? '',
      separator: (json['separator'] as String?) ?? '',
    );
  }
}
