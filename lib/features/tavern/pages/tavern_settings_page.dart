import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/tavern/models/tavern_diagnostics.dart';
import '../../../core/tavern/models/tavern_route_check.dart';
import '../../../core/tavern/providers/tavern_panel_controller.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../widgets/tavern_protection_sheet.dart';
import 'tavern_extensions_page.dart';
import 'tavern_prompt_inspector_page.dart';
import 'tavern_route_report_page.dart';
import '../widgets/tavern_variable_viewer.dart';

class TavernSettingsPage extends StatelessWidget {
  const TavernSettingsPage({super.key, required this.controller});

  final TavernPanelController controller;

  String _routeSummary(AppLocalizations l10n) {
    final checks = controller.settings.routeChecks;
    if (checks.isEmpty) return l10n.tavernRouteReportSubtitle;
    final latest = checks.first;
    final verdict = switch (latest.verdict) {
      TavernRouteVerdict.match => l10n.tavernRouteVerdictMatch,
      TavernRouteVerdict.mismatch => l10n.tavernRouteVerdictMismatch,
      TavernRouteVerdict.unverified => l10n.tavernRouteVerdictUnverified,
    };
    final model = latest.servedModel.trim().isNotEmpty
        ? latest.servedModel
        : latest.expectedModel;
    return '${l10n.tavernRouteLatest}：$verdict'
        '${model.trim().isEmpty ? '' : ' · $model'}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: Text(l10n.tavernSettingsTitle)),
          body: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              SwitchListTile(
                value: controller.enabled,
                title: Text(l10n.tavernSettingsEnabled),
                subtitle: Text(
                  controller.supported
                      ? l10n.tavernSettingsEnabledHint
                      : l10n.tavernSettingsMobileOnly,
                ),
                onChanged: controller.supported
                    ? (value) async {
                        if (!value) {
                          await controller.setEnabled(false);
                          return;
                        }
                        final confirmed = await _confirmEnable(context);
                        if (confirmed) await controller.setEnabled(true);
                      }
                    : null,
              ),
              SwitchListTile(
                value: controller.mvuEnabled,
                title: Text(l10n.tavernSettingsMvu),
                subtitle: Text(l10n.tavernSettingsMvuHint),
                onChanged: controller.enabled && controller.supported
                    ? (value) => controller.setMvuEnabled(value)
                    : null,
              ),
              ListTile(
                leading: const Icon(Lucide.Shield),
                title: Text(l10n.tavernProtectionEntry),
                subtitle: Text(l10n.tavernProtectionEntryGlobal),
                onTap: () => showTavernProtectionSheet(
                  context,
                  target: TavernProtectionEditTarget.global,
                ),
              ),
              ListTile(
                leading: const Icon(Lucide.Route),
                title: Text(l10n.tavernRouteReport),
                subtitle: Text(_routeSummary(l10n)),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const TavernRouteReportPage(),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Lucide.Eye),
                title: Text(l10n.tavernPromptInspector),
                subtitle: Text(l10n.tavernPromptInspectorSubtitle),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const TavernPromptInspectorPage(),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Lucide.Package),
                title: const Text('声明式扩展包'),
                subtitle: const Text('导入与管理提示词、正则与变量扩展（零代码执行）'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const TavernExtensionsPage(),
                  ),
                ),
              ),
              const Divider(),
              SwitchListTile(
                value: controller.settings.bridgeAllowWrite,
                title: const Text('允许前端卡修改世界书与消息'),
                subtitle: const Text('控制世界书增删改、角色绑定及创建/删除消息'),
                onChanged: (v) => controller.setBridgeAllowWrite(v),
              ),
              SwitchListTile(
                value: controller.settings.bridgeAllowGenerateRaw,
                title: const Text('允许前端卡后台静默生成'),
                subtitle: Text(
                  '今日已用 ${controller.settings.generateRawUsedToday()} / '
                  '${controller.settings.bridgeGenerateRawDailyLimit == 0 ? '不限' : '${controller.settings.bridgeGenerateRawDailyLimit} 次'}',
                ),
                onChanged: (v) => controller.setBridgeAllowGenerateRaw(v),
              ),
              ListTile(
                leading: const Icon(Lucide.Gauge),
                title: const Text('静默生成每日上限'),
                subtitle: Text(
                  controller.settings.bridgeGenerateRawDailyLimit == 0
                      ? '不限制'
                      : '每天最多 ${controller.settings.bridgeGenerateRawDailyLimit} 次（防恶意脚本刷额度）',
                ),
                onTap: () => _pickGenerateRawLimit(context, controller),
              ),
              if (controller.supported)
                _DiagnosticsSection(controller: controller),
              const Divider(),
              ListTile(
                leading: const Icon(Lucide.Code),
                title: Text(l10n.tavernSettingsCacheTitle),
                subtitle: Text(l10n.tavernSettingsCacheHint),
              ),
              ListTile(
                leading: const Icon(Lucide.Braces),
                title: Text(l10n.tavernVariablesTitle),
                subtitle: Text(l10n.tavernVariablesViewHint),
                onTap: () => showTavernVariableViewer(context, controller),
              ),
              ListTile(
                leading: const Icon(Lucide.Trash2),
                title: Text(l10n.tavernSettingsClearVariables),
                onTap: () async {
                  final confirmed = await _confirmClear(context);
                  if (!confirmed) return;
                  await controller.clearChatVariables();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.tavernSettingsClearDone)),
                  );
                },
              ),
              const Divider(),
              ExpansionTile(
                title: Text(l10n.tavernSettingsLogs),
                children: [
                  if (controller.logs.isEmpty)
                    ListTile(title: Text(l10n.tavernSettingsLogsEmpty))
                  else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: SelectableText(
                        controller.logs.reversed.join('\n'),
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickGenerateRawLimit(
    BuildContext context,
    TavernPanelController controller,
  ) async {
    final options = <int>[20, 50, 100, 0];
    final current = controller.settings.bridgeGenerateRawDailyLimit;
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('静默生成每日上限'),
        children: [
          for (final limit in options)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(limit),
              child: Row(
                children: [
                  Expanded(child: Text(limit == 0 ? '不限制' : '每天 $limit 次')),
                  if (current == limit) const Icon(Lucide.Check, size: 18),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked != null) {
      await controller.setBridgeGenerateRawDailyLimit(picked);
    }
  }

  Future<bool> _confirmEnable(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.tavernFirstRunTitle),
        content: Text(l10n.tavernFirstRunMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.homePageCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.tavernFirstRunConfirm),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<bool> _confirmClear(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.tavernSettingsClearVariables),
        content: Text(l10n.tavernSettingsClearConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.homePageCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.tavernFirstRunConfirm),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}

class _DiagnosticsSection extends StatelessWidget {
  const _DiagnosticsSection({required this.controller});

  final TavernPanelController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final d = controller.diagnostics;
    final flags = <String>[
      if (d.latestHasSuot) l10n.tavernDiagnosticsSuot,
      if (d.latestHasHtmlCard) l10n.tavernDiagnosticsHtml,
    ];
    final latest = !d.hasLatestAssistant || flags.isEmpty
        ? l10n.tavernDiagnosticsNone
        : flags.join(' · ');
    final conversation = d.conversationId == null
        ? l10n.tavernDiagnosticsNone
        : '${d.conversationTitle.trim().isEmpty ? d.conversationId : d.conversationTitle.trim()}'
              ' · ${d.messageCount} ${l10n.tavernDiagnosticsMessages}';
    final presetName = d.presetName?.trim() ?? '';
    final preset = presetName.isNotEmpty
        ? presetName
        : d.enabled
        ? l10n.tavernDiagnosticsUnbound
        : l10n.tavernDiagnosticsNone;
    final hint = _hint(l10n, d);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Lucide.Activity, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.tavernDiagnosticsTitle,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              TextButton.icon(
                onPressed: d.enabled
                    ? () => unawaited(controller.refresh())
                    : null,
                icon: const Icon(Lucide.RefreshCw, size: 16),
                label: Text(l10n.tavernDiagnosticsRescan),
              ),
            ],
          ),
          _row(
            context,
            l10n.tavernDiagnosticsPanel,
            d.enabled ? l10n.tavernDiagnosticsOn : l10n.tavernDiagnosticsOff,
          ),
          _row(context, l10n.tavernDiagnosticsConversation, conversation),
          _row(context, l10n.tavernDiagnosticsPreset, preset),
          _row(
            context,
            l10n.tavernDiagnosticsRules,
            '${d.presetRuleCount} / ${d.visualRuleCount}',
          ),
          _row(context, l10n.tavernDiagnosticsCards, '${d.cardCount}'),
          _row(context, l10n.tavernDiagnosticsLatest, latest),
          _row(
            context,
            l10n.tavernDiagnosticsLastScan,
            d.refreshedAt == null
                ? l10n.tavernDiagnosticsNone
                : _time(d.refreshedAt!),
          ),
          if (d.lastError != null) ...[
            const SizedBox(height: 6),
            SelectableText(
              '${l10n.tavernDiagnosticsError}: ${d.lastError}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          if (hint != null) ...[
            const SizedBox(height: 6),
            Text(
              hint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }

  String _time(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(value.hour)}:${two(value.minute)}:${two(value.second)}';
  }

  String? _hint(AppLocalizations l10n, TavernDiagnostics d) {
    if (!d.enabled) return l10n.tavernDiagnosticsDisabledHint;
    if (!d.hasLatestAssistant) return l10n.tavernDiagnosticsNoAssistantHint;
    if (!d.latestHasSuot) return null;
    if (d.presetName == null || d.presetName!.trim().isEmpty) {
      return l10n.tavernDiagnosticsNoPresetHint;
    }
    if (!d.presetRawPresent) return l10n.tavernDiagnosticsNoRawHint;
    if (d.presetRuleCount == 0) return l10n.tavernDiagnosticsNoRulesHint;
    if (d.cardCount == 0) return l10n.tavernDiagnosticsNoCardHint;
    return null;
  }
}
