import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/preset/chat_preset.dart';
import '../../../core/models/preset/preset_prompt_block.dart';
import '../../../core/providers/preset_provider.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/ios_switch.dart';
import '../../../shared/widgets/ios_tactile.dart';
import '../../../shared/widgets/ios_tile_button.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/snackbar.dart';
import '../../../theme/app_font_weights.dart';
import '../../settings/widgets/custom_theme_widgets.dart';
import '../preset_display.dart';

class PresetDetailPage extends StatelessWidget {
  const PresetDetailPage({super.key, required this.presetId});

  final String presetId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Consumer<PresetProvider>(
      builder: (context, provider, _) {
        final preset = provider.byId(presetId);
        if (preset == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: Text(l10n.presetNotFound)),
          );
        }
        final hasTemplates =
            preset.contextTemplate != null ||
            preset.instructTemplate != null ||
            preset.sysprompt != null ||
            preset.reasoning != null;
        return Scaffold(
          appBar: AppBar(
            title: Text(preset.name),
            actions: [
              IosIconButton(
                icon: Lucide.Trash2,
                tooltip: l10n.presetDeleteTitle,
                onTap: () => _confirmDelete(context, provider, preset),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              _OverviewCard(preset: preset),
              const SizedBox(height: 12),
              _PromptsCard(preset: preset, provider: provider),
              if (hasTemplates) ...[
                const SizedBox(height: 12),
                _TemplatesCard(preset: preset),
              ],
              if (preset.warnings.isNotEmpty) ...[
                const SizedBox(height: 12),
                _ListCard(
                  title: l10n.presetDetailWarnings,
                  items: preset.warnings,
                ),
              ],
              if (preset.unsupportedFields.isNotEmpty) ...[
                const SizedBox(height: 12),
                _ListCard(
                  title: l10n.presetDetailUnsupported,
                  items: preset.unsupportedFields,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    PresetProvider provider,
    ChatPreset preset,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final confirmed = await showAppDialog<bool>(
      context,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.presetDeleteTitle,
              style: TextStyle(
                fontSize: 16,
                fontWeight: AppFontWeights.semibold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.presetDeleteConfirm,
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: IosTileButton(
                    icon: Lucide.X,
                    label: l10n.presetPageCancel,
                    onTap: () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: IosTileButton(
                    icon: Lucide.Trash2,
                    label: l10n.presetPageDelete,
                    backgroundColor: cs.error,
                    onTap: () => Navigator.of(context).pop(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    await provider.delete(preset.id);
    if (context.mounted) Navigator.of(context).pop();
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.preset});

  final ChatPreset preset;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final samplerSummary = presetSamplerSummary(preset.samplers);
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            preset.name,
            style: TextStyle(fontSize: 16, fontWeight: AppFontWeights.semibold),
          ),
          const SizedBox(height: 2),
          Text(
            presetFormatLabel(preset.importFormat),
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          if (preset.sourceFileName != null)
            _DetailRow(
              label: l10n.presetDetailSource,
              value: preset.sourceFileName!,
            ),
          _DetailRow(
            label: l10n.presetDetailPrompts,
            value: presetPromptsSummary(preset),
          ),
          if (samplerSummary.isNotEmpty)
            _DetailRow(label: l10n.presetDetailSamplers, value: samplerSummary),
          if (preset.absolutePromptCount > 0)
            _DetailRow(
              label: l10n.presetDetailDepth,
              value: '${preset.absolutePromptCount}',
            ),
        ],
      ),
    );
  }
}

class _PromptsCard extends StatelessWidget {
  const _PromptsCard({required this.preset, required this.provider});

  final ChatPreset preset;
  final PresetProvider provider;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final prompts = List<PresetPromptBlock>.of(preset.prompts)
      ..sort((a, b) => a.order.compareTo(b.order));
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.presetDetailPrompts,
            style: TextStyle(fontSize: 15, fontWeight: AppFontWeights.semibold),
          ),
          const SizedBox(height: 8),
          for (final block in prompts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          block.name.isNotEmpty ? block.name : block.identifier,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _promptSubtitle(block),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IosSwitch(
                    value: block.enabled,
                    onChanged: (value) => _toggle(context, block, value),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _promptSubtitle(PresetPromptBlock block) {
    final parts = <String>[
      if (block.identifier.isNotEmpty) block.identifier,
      block.role.name,
      if (block.injectionPosition == PresetInjectionPosition.absolute)
        'depth ${block.injectionDepth}',
    ];
    return parts.join(' · ');
  }

  Future<void> _toggle(
    BuildContext context,
    PresetPromptBlock block,
    bool value,
  ) async {
    final next = [
      for (final item in preset.prompts)
        if (item.id == block.id) item.copyWith(enabled: value) else item,
    ];
    await provider.update(preset.copyWith(prompts: next));
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      message: AppLocalizations.of(context)!.presetChangedCacheHint,
      type: NotificationType.info,
    );
  }
}

class _TemplatesCard extends StatelessWidget {
  const _TemplatesCard({required this.preset});

  final ChatPreset preset;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final rows = <Widget>[];
    final contextTemplate = preset.contextTemplate;
    if (contextTemplate != null) {
      rows.add(
        _DetailRow(
          label: l10n.presetDetailContext,
          value: _preview(contextTemplate.storyString),
        ),
      );
    }
    final instruct = preset.instructTemplate;
    if (instruct != null) {
      rows.add(
        _DetailRow(
          label: l10n.presetDetailInstruct,
          value:
              '${instruct.inputSequence} → ${instruct.outputSequence}'
              '${instruct.stopSequence.isEmpty ? '' : ' · ${instruct.stopSequence}'}',
        ),
      );
    }
    final sysprompt = preset.sysprompt;
    if (sysprompt != null) {
      rows.add(
        _DetailRow(
          label: l10n.presetDetailSysprompt,
          value: _preview(sysprompt.content),
        ),
      );
    }
    final reasoning = preset.reasoning;
    if (reasoning != null) {
      rows.add(
        _DetailRow(
          label: l10n.presetDetailReasoning,
          value:
              '${reasoning.prefix} … ${reasoning.suffix}'
              '${reasoning.separator.isEmpty ? '' : ' · ${reasoning.separator}'}',
        ),
      );
    }
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.presetDetailTemplates,
            style: TextStyle(fontSize: 15, fontWeight: AppFontWeights.semibold),
          ),
          const SizedBox(height: 8),
          ...rows,
        ],
      ),
    );
  }

  String _preview(String value) {
    final flattened = value.replaceAll('\n', ' ').trim();
    if (flattened.length <= 160) return flattened;
    return '${flattened.substring(0, 160)}…';
  }
}

class _ListCard extends StatelessWidget {
  const _ListCard({required this.title, required this.items});

  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 15, fontWeight: AppFontWeights.semibold),
          ),
          const SizedBox(height: 6),
          for (final item in items.take(20))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                '• $item',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
            ),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}
