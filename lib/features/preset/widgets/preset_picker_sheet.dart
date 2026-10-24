import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/preset/chat_preset.dart';
import '../../../core/providers/preset_provider.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/form_sheet.dart';
import '../../../shared/widgets/ios_tile_button.dart';
import '../../settings/widgets/custom_theme_widgets.dart';

sealed class PresetChoice {
  const PresetChoice();
}

final class PresetInheritChoice extends PresetChoice {
  const PresetInheritChoice();
}

final class PresetNoneChoice extends PresetChoice {
  const PresetNoneChoice();
}

final class PresetSelectedChoice extends PresetChoice {
  const PresetSelectedChoice(this.presetId);

  final String presetId;
}

Future<PresetChoice?> showPresetPicker(
  BuildContext context, {
  required String? currentPresetId,
  required bool allowInherit,
  bool desktop = false,
}) {
  final child = _PresetPicker(
    currentPresetId: currentPresetId,
    allowInherit: allowInherit,
  );
  if (desktop) {
    return showAppDialog<PresetChoice>(context, maxWidth: 520, child: child);
  }
  return showFormSheet<PresetChoice>(context, builder: (_) => child);
}

class _PresetPicker extends StatelessWidget {
  const _PresetPicker({
    required this.currentPresetId,
    required this.allowInherit,
  });

  final String? currentPresetId;
  final bool allowInherit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final presets =
        context.watch<PresetProvider?>()?.presets ?? const <ChatPreset>[];
    final cs = Theme.of(context).colorScheme;
    final children = <Widget>[];

    if (allowInherit) {
      children.add(
        IosTileButton(
          icon: Lucide.RotateCcw,
          label: l10n.presetInherit,
          onTap: () => Navigator.of(context).pop(const PresetInheritChoice()),
        ),
      );
      children.add(const SizedBox(height: 8));
    }
    children.add(
      IosTileButton(
        icon: Lucide.X,
        label: l10n.presetNone,
        onTap: () => Navigator.of(context).pop(const PresetNoneChoice()),
      ),
    );

    for (final preset in presets) {
      children.add(const SizedBox(height: 8));
      children.add(
        IosTileButton(
          icon: Lucide.Layers,
          label: preset.name,
          backgroundColor: preset.id == currentPresetId ? cs.primary : null,
          onTap: () =>
              Navigator.of(context).pop(PresetSelectedChoice(preset.id)),
        ),
      );
    }

    if (presets.isEmpty) {
      children.add(const SizedBox(height: 12));
      children.add(
        Text(
          l10n.presetEmptyHint,
          style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
        ),
      );
    }

    return FormSheet(title: l10n.presetPageTitle, children: children);
  }
}
