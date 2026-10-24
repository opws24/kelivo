import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
    final presets = context.watch<PresetProvider>().presets;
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
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: presets.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final preset = presets[index];
                final cs = Theme.of(context).colorScheme;
                final samplerSummary = presetSamplerSummary(preset.samplers);
                return SectionCard(
                  padding: EdgeInsets.zero,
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
                          Icon(Lucide.Layers, size: 20, color: cs.onSurface),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  preset.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: AppFontWeights.semibold,
                                  ),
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
                          Icon(
                            Lucide.ChevronRight,
                            size: 16,
                            color: cs.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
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
