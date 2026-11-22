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
    '[--know tier] [--trunc chars] [--alias model] [--no-pin] [--no-wash] [--off]';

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

  T _pick<T extends Enum>(List<T> values, String? name, String label) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    _fail('未知 $label 档位：$name');
  }

  var config = profile.copyWith(enabled: enabled, pinRoute: pin, wash: wash);
  if (jail != null) {
    config = config.copyWith(jail: _pick(TavernJailTier.values, jail, 'jail'));
  }
  if (charm != null) {
    config = config.copyWith(
      charm: _pick(TavernNarrativeTier.values, charm, 'charm'),
    );
  }
  if (know != null) {
    config = config.copyWith(
      know: _pick(TavernNarrativeTier.values, know, 'know'),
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
  stdout.writeln('把这个文件导入 Hearth 即可生效（原文件未改动）。');
}
