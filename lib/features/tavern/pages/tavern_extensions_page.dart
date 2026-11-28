import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/tavern/models/tavern_extension_pack.dart';
import '../../../core/tavern/services/tavern_extension_store.dart';
import '../../../icons/lucide_adapter.dart';

class TavernExtensionsPage extends StatelessWidget {
  const TavernExtensionsPage({super.key});

  Future<void> _importPack(BuildContext context) async {
    final store = context.read<TavernExtensionStore>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      String raw;
      if (file.bytes != null) {
        raw = utf8.decode(file.bytes!);
      } else if (file.path != null) {
        raw = await File(file.path!).readAsString();
      } else {
        return;
      }
      final fallbackName = file.name.replaceFirst(
        RegExp(r'\.json$', caseSensitive: false),
        '',
      );
      final pack = await store.importJson(raw, fallbackName: fallbackName);
      messenger.showSnackBar(SnackBar(content: Text('已导入扩展包：${pack.name}')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('导入失败：$e')));
    }
  }

  void _showPackDetails(BuildContext context, TavernExtensionPack pack) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(pack.name),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (pack.description.isNotEmpty) ...[
                Text(pack.description),
                const SizedBox(height: 12),
              ],
              Text(
                '版本：${pack.version}${pack.author.isNotEmpty ? ' · 作者：${pack.author}' : ''}',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Text(
                '提示词注入（${pack.prompts.length}）',
                style: Theme.of(ctx).textTheme.titleSmall,
              ),
              for (final p in pack.prompts)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '• [${p.position.toJson()} / ${p.role}] ${p.content.length > 80 ? '${p.content.substring(0, 80)}…' : p.content}',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                '正则规则（${pack.regexRules.length}）',
                style: Theme.of(ctx).textTheme.titleSmall,
              ),
              for (final r in pack.regexRules)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '• ${r.name.isEmpty ? r.pattern : r.name} (${r.visualOnly ? '仅显示' : '发送'})',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                ),
              if (pack.variables.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  '预设变量（${pack.variables.length}）',
                  style: Theme.of(ctx).textTheme.titleSmall,
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TavernExtensionStore>();
    final packs = store.packs;

    return Scaffold(
      appBar: AppBar(
        title: const Text('声明式扩展包'),
        actions: [
          IconButton(
            tooltip: '导入扩展包 JSON',
            icon: const Icon(Lucide.Plus),
            onPressed: () => _importPack(context),
          ),
        ],
      ),
      body: packs.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Lucide.Package, size: 48),
                    const SizedBox(height: 12),
                    const Text('暂无已安装的声明式扩展包'),
                    const SizedBox(height: 6),
                    Text(
                      '支持导入 hearth_extension_v1 扩展包或 SillyTavern 正则脚本 JSON（零代码执行，可审计）',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _importPack(context),
                      icon: const Icon(Lucide.Import),
                      label: const Text('导入 JSON'),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: packs.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final pack = packs[index];
                final summary = <String>[
                  if (pack.prompts.isNotEmpty) '提示词 ${pack.prompts.length}',
                  if (pack.regexRules.isNotEmpty)
                    '正则 ${pack.regexRules.length}',
                  if (pack.variables.isNotEmpty) '变量 ${pack.variables.length}',
                ].join(' · ');
                return ListTile(
                  leading: const Icon(Lucide.Package),
                  title: Text(pack.name),
                  subtitle: Text(
                    summary.isEmpty
                        ? pack.description
                        : '${pack.version} · $summary',
                  ),
                  onTap: () => _showPackDetails(context, pack),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        value: pack.enabled,
                        onChanged: (v) => store.setEnabled(pack.id, v),
                      ),
                      IconButton(
                        tooltip: '删除',
                        icon: const Icon(Lucide.Trash2),
                        onPressed: () => store.remove(pack.id),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
