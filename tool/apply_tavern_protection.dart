// Attaches a Tavern protection profile to a SillyTavern preset JSON file.
//
// The app reads the block from `extensions.kelivo.protection`; re-import the
// written file into Hearth to activate it.
//
// Usage:
//   dart run tool/apply_tavern_protection.dart <preset.json> [options]
//
// Options:
//   --out <path>        Output path (default: <preset>.protected.json)
//   --profile <name>    luke467 (default)
//   --jail <tier>       off|safe|strong|supreme|only
//   --charm <tier>      off|lite|mid|full
//   --know <tier>       off|lite|mid|full
//   --trunc <chars>     0|800|1200|1800
//   --alias <model>     Force the outgoing model name
//   --no-pin            Do not send allow_fallbacks=false
//   --no-wash           Leave preset phrases untouched
//   --off               Write an explicitly disabled block
//   --no-clean-shell    Keep TavernHelper-only markers and the <game> wrapper
//   --materialize       Write charm/know text into a real prompt block

import 'dart:convert';
import 'dart:io';

import 'package:Kelivo/core/models/preset/tavern_protection.dart';
import 'package:Kelivo/core/services/preset/tavern_protection_profile.dart';

Never _fail(String message) {
  stderr.writeln(message);
  exit(64);
}

const _usage =
    'dart run tool/apply_tavern_protection.dart <preset.json> '
    '[--out path] [--profile luke467] [--jail tier] [--charm tier] '
    '[--know tier] [--trunc chars] [--alias model] [--no-pin] [--no-wash] '
    '[--off] [--no-clean-shell] [--materialize]';

void main(List<String> args) {
  if (args.isEmpty) _fail(_usage);
  final inputPath = args.first;
  final input = File(inputPath);
  if (!input.existsSync()) _fail('找不到预设文件：$inputPath');

  var outputPath = '$inputPath.protected.json';
  var profileName = 'luke467';
  String? jail;
  String? charm;
  String? know;
  int? trunc;
  String? alias;
  var pin = true;
  var wash = true;
  var enabled = true;
  var cleanShell = true;
  var materialize = false;

  for (var i = 1; i < args.length; i++) {
    final arg = args[i];
    String next() {
      if (i + 1 >= args.length) _fail('$arg 需要一个值');
      return args[++i];
    }

    switch (arg) {
      case '--out':
        outputPath = next();
      case '--profile':
        profileName = next();
      case '--jail':
        jail = next();
      case '--charm':
        charm = next();
      case '--know':
        know = next();
      case '--trunc':
        trunc = int.tryParse(next()) ?? _fail('--trunc 需要数字');
      case '--alias':
        alias = next();
      case '--no-pin':
        pin = false;
      case '--no-wash':
        wash = false;
      case '--off':
        enabled = false;
      case '--no-clean-shell':
        cleanShell = false;
      case '--materialize':
        materialize = true;
      default:
        _fail('未知参数：$arg\n$_usage');
    }
  }

  final profile = TavernProtectionProfile.profiles[profileName];
  if (profile == null) {
    _fail(
      '未知档案：$profileName（可选：${TavernProtectionProfile.profiles.keys.join(', ')}）',
    );
  }

  T pick<T extends Enum>(List<T> values, String? name, String label) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    _fail('未知 $label 档位：$name');
  }

  var config = profile.copyWith(enabled: enabled, pinRoute: pin, wash: wash);
  if (jail != null) {
    config = config.copyWith(jail: pick(TavernJailTier.values, jail, 'jail'));
  }
  if (charm != null) {
    config = config.copyWith(
      charm: pick(TavernNarrativeTier.values, charm, 'charm'),
    );
  }
  if (know != null) {
    config = config.copyWith(
      know: pick(TavernNarrativeTier.values, know, 'know'),
    );
  }
  if (trunc != null) {
    config = config.copyWith(
      truncation: config.truncation.copyWith(lengthAnchor: trunc),
    );
  }
  if (alias != null) config = config.copyWith(modelAlias: alias);

  final decoded = jsonDecode(input.readAsStringSync());
  if (decoded is! Map) _fail('预设文件顶层不是对象');
  final preset = decoded.map((key, value) => MapEntry(key.toString(), value));

  // The preset's own `name` wins over the file name on import. Reuse the
  // output file stem so the cleaned copy is distinguishable from the original
  // in the preset picker.
  final outputStem = outputPath
      .replaceAll('\\', '/')
      .split('/')
      .last
      .replaceFirst(RegExp(r'\.json$', caseSensitive: false), '')
      .trim();
  if (outputStem.isNotEmpty) preset['name'] = outputStem;

  if (cleanShell) _cleanShell(preset);
  if (materialize) {
    final written = _materializeNarrative(preset, config);
    if (written) {
      // The prompt block now owns the narrative text; leaving the tiers on
      // would inject the same paragraphs a second time at send time.
      config = config.copyWith(
        charm: TavernNarrativeTier.off,
        know: TavernNarrativeTier.off,
      );
    }
  }
  final extensions = preset['extensions'];
  final extensionMap = extensions is Map
      ? extensions.map((key, value) => MapEntry(key.toString(), value))
      : <String, dynamic>{};
  final kelivo = extensionMap['kelivo'];
  final kelivoMap = kelivo is Map
      ? kelivo.map((key, value) => MapEntry(key.toString(), value))
      : <String, dynamic>{};
  kelivoMap['protection'] = config.toJson();
  extensionMap['kelivo'] = kelivoMap;
  preset['extensions'] = extensionMap;

  final out = File(outputPath);
  out.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(preset),
    encoding: utf8,
  );

  stdout.writeln('已写入：${out.absolute.path}');
  stdout.writeln(
    '档案 $profileName · jail=${config.jail.name} · trunc=${config.truncation.resolvedLengthAnchor} '
    '· charm=${config.charm.name} · know=${config.know.name}',
  );
  if (cleanShell) {
    stdout.writeln('已清壳：关闭 <game> 包裹、移除 catgodml 标记与插件死数据。');
  }
  stdout.writeln('把这个文件导入 Hearth 即可生效（原文件未改动）。');
}

final RegExp _catgodToken = RegExp(r'<<<\|catgodml\|[\s\S]*?>>>');
final RegExp _stComment = RegExp(r'\{\{//[\s\S]*?\}\}');

/// Removes everything that only the TavernHelper/SPreset plugin understands
/// and stops the model from wrapping the prose in `<game>`.
void _cleanShell(Map<String, dynamic> preset) {
  // Hearth reads this instead of the ST UI toggle; false turns native
  // reasoning off so the faux <think_nya> chain is not paid for twice.
  preset['show_thoughts'] = false;

  final prompts = preset['prompts'];
  if (prompts is List) {
    // 170 KB of script configuration that Hearth never executes.
    prompts.removeWhere(
      (item) => item is Map && item['identifier'] == 'SPresetSettings',
    );
    _removeFromOrder(preset, 'SPresetSettings');
    for (final item in prompts) {
      if (item is! Map) continue;
      final content = item['content'];
      if (content is! String) continue;
      var cleaned = content
          .replaceAll(_catgodToken, '')
          .replaceAll(_stComment, '');
      if (cleaned.contains('<game>')) {
        // The block only exists to ask for the wrapper; with the wrapper gone
        // the instruction is pure noise. Hearth reads `enabled` from
        // `prompt_order`, so both copies must change.
        item['enabled'] = false;
        final identifier = item['identifier'];
        if (identifier is String) {
          _setOrderEnabled(preset, identifier, false);
        }
      }
      item['content'] = cleaned;
    }
  }

  final extensions = preset['extensions'];
  if (extensions is Map) {
    extensions.remove('SPreset');
    extensions.remove('tavern_helper');
    final scripts = extensions['regex_scripts'];
    if (scripts is List) {
      scripts.removeWhere(
        (item) =>
            item is Map &&
            (item['id'] == 'hearth-strip-game-visual' ||
                item['id'] == 'hearth-strip-game-send'),
      );
      for (final entry in <(String, bool)>[
        ('hearth-strip-game-visual', true),
        ('hearth-strip-game-send', false),
      ]) {
        scripts.add(<String, dynamic>{
          'id': entry.$1,
          'scriptName': 'Hearth 清理 <game> 标签',
          'findRegex': '/<\\/?game[^>]*>/gi',
          'replaceString': '',
          'trimStrings': const <String>[],
          'placement': const [1, 2],
          'disabled': false,
          'markdownOnly': entry.$2,
          'promptOnly': !entry.$2,
          'runOnEdit': true,
          'substituteRegex': 0,
        });
      }
    }
  }
}

void _setOrderEnabled(
  Map<String, dynamic> preset,
  String identifier,
  bool enabled,
) {
  final orders = preset['prompt_order'];
  if (orders is! List) return;
  for (final order in orders) {
    if (order is! Map) continue;
    final list = order['order'];
    if (list is! List) continue;
    for (final entry in list) {
      if (entry is Map && entry['identifier'] == identifier) {
        entry['enabled'] = enabled;
      }
    }
  }
}

void _removeFromOrder(Map<String, dynamic> preset, String identifier) {
  final orders = preset['prompt_order'];
  if (orders is! List) return;
  for (final order in orders) {
    if (order is! Map) continue;
    final list = order['order'];
    if (list is! List) continue;
    list.removeWhere(
      (entry) => entry is Map && entry['identifier'] == identifier,
    );
  }
}

/// Writes charm/know text into a real prompt block. Returns whether anything
/// was written.
bool _materializeNarrative(
  Map<String, dynamic> preset,
  TavernProtectionConfig config,
) {
  final parts = <String>[];
  final charm = TavernProtectionProfile.narrativeCharm(config.charm);
  if (charm != null) parts.add(charm);
  final know = TavernProtectionProfile.narrativeKnow(config.know);
  if (know != null) parts.add(know);
  if (parts.isEmpty) return false;

  const id = 'hearth-protection-narrative';
  final prompts = preset['prompts'];
  if (prompts is! List) return false;
  prompts.removeWhere((item) => item is Map && item['identifier'] == id);
  prompts.add(<String, dynamic>{
    'identifier': id,
    'name': '🛡️守护层·叙述（Hearth 生成）',
    'role': 'system',
    'content':
        '${TavernProtectionProfile.narrativeOpen}\n'
        '${parts.join('\n\n')}\n'
        '${TavernProtectionProfile.narrativeClose}',
    'enabled': true,
    'injection_position': 0,
    'injection_depth': 4,
    'system_prompt': false,
    'marker': false,
  });

  final orders = preset['prompt_order'];
  if (orders is List) {
    for (final order in orders) {
      if (order is! Map) continue;
      final list = order['order'];
      if (list is! List) continue;
      list.removeWhere((item) => item is Map && item['identifier'] == id);
      list.add(<String, dynamic>{'identifier': id, 'enabled': true});
    }
  }
  return true;
}
