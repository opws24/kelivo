import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/preset/chat_preset.dart';
import '../../../core/providers/preset_provider.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/ios_tactile.dart';
import '../../../shared/widgets/ios_tile_button.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../theme/app_font_weights.dart';
import '../preset_display.dart';
import '../widgets/preset_import_flow.dart';
import 'preset_detail_page.dart';

class PresetsPage extends StatelessWidget {
  const PresetsPage({super.key, this.desktop = false});

  final bool desktop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final provider = context.watch<PresetProvider>();
    final presets = provider.presets;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.presetPageTitle),
        actions: [
          IosIconButton(
            icon: Lucide.Download,
            tooltip: l10n.providersPageImportTooltip,
            onTap: () => importPresetFromFile(context, desktop: desktop),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: presets.isEmpty
          ? _EmptyState(
              onImport: () => importPresetFromFile(context, desktop: desktop),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                _GlobalPresetCard(provider: provider),
                const SizedBox(height: 12),
                for (var index = 0; index < presets.length; index++) ...[
                  if (index > 0) const SizedBox(height: 8),
                  _PresetCard(preset: presets[index], provider: provider),
                ],
              ],
            ),
    );
  }
}

class _GlobalPresetCard extends StatelessWidget {
  const _GlobalPresetCard({required this.provider});

  final PresetProvider provider;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final active = provider.activePreset;
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(Lucide.Globe, size: 20, color: cs.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.presetGlobalSectionTitle,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: AppFontWeights.semibold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  active?.name ?? l10n.presetGlobalNone,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.presetGlobalHint,
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (active != null)
            IosIconButton(
              icon: Lucide.XCircle,
              tooltip: l10n.presetNone,
              color: cs.onSurfaceVariant,
              onTap: () => provider.setActivePreset(null),
            ),
        ],
      ),
    );
  }
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({required this.preset, required this.provider});

  final ChatPreset preset;
  final PresetProvider provider;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final active = provider.activePresetId == preset.id;
    final samplerSummary = presetSamplerSummary(preset.samplers);
    return SectionCard(
      padding: EdgeInsets.zero,
      variant: active
          ? SectionCardVariant.emphasized
          : SectionCardVariant.standard,
      child: IosCardPress(
        baseColor: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PresetDetailPage(presetId: preset.id),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(
                Lucide.Layers,
                size: 20,
                color: active ? cs.primary : cs.onSurface,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            preset.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: AppFontWeights.semibold,
                            ),
                          ),
                        ),
                        if (active) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: cs.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              l10n.presetGlobalBadge,
                              style: TextStyle(fontSize: 10, color: cs.primary),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${presetFormatLabel(preset.importFormat)} · ${presetPromptsSummary(preset)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    if (samplerSummary.isNotEmpty)
                      Text(
                        samplerSummary,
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
              IosIconButton(
                icon: active ? Lucide.CheckCircle : Lucide.circleDot,
                color: active ? cs.primary : cs.onSurfaceVariant,
                tooltip: l10n.presetGlobalSetAction,
                onTap: () =>
                    provider.setActivePreset(active ? null : preset.id),
              ),
              Icon(Lucide.ChevronRight, size: 16, color: cs.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onImport});

  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Lucide.Layers, size: 44, color: cs.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(
              l10n.presetEmptyTitle,
              style: TextStyle(
                fontSize: 16,
                fontWeight: AppFontWeights.semibold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.presetEmptyHint,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            IosTileButton(
              icon: Lucide.Download,
              label: l10n.presetImportButton,
              backgroundColor: cs.primary,
              onTap: onImport,
            ),
          ],
        ),
      ),
    );
  }
}
