import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/preset/chat_preset.dart';
import '../../../core/providers/preset_provider.dart';
import '../../../core/services/sillytavern/sillytavern_import.dart';
import '../../../core/services/sillytavern/st_import_result.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/form_sheet.dart';
import '../../../shared/widgets/ios_tile_button.dart';
import '../../../shared/widgets/snackbar.dart';
import '../../settings/widgets/custom_theme_widgets.dart';
import '../preset_display.dart';

Future<void> importPresetFromFile(
  BuildContext context, {
  bool desktop = false,
}) async {
  final l10n = AppLocalizations.of(context)!;
  FilePickerResult? picked;
  try {
    picked = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: const ['json'],
      withData: true,
    );
  } catch (_) {
    return;
  }
  if (picked == null || picked.files.isEmpty) return;

  final file = picked.files.first;
  Uint8List? bytes = file.bytes;
  if (bytes == null && file.path != null) {
    try {
      bytes = await File(file.path!).readAsBytes();
    } catch (_) {
      bytes = null;
    }
  }
  if (bytes == null || bytes.isEmpty) {
    if (context.mounted) {
      showAppSnackBar(
        context,
        message: l10n.presetImportEmpty,
        type: NotificationType.error,
      );
    }
    return;
  }

  final imported = parseSillyTavernBytes(bytes, fileName: file.name);
  final preset = imported.preset;
  if (preset == null) {
    final message = imported.warnings.isNotEmpty
        ? imported.warnings.first
        : l10n.presetImportUnsupported;
    if (context.mounted) {
      showAppSnackBar(context, message: message, type: NotificationType.error);
    }
    return;
  }

  if (!context.mounted) return;
  final confirmed = await _showPreview(
    context,
    preset: preset,
    result: imported,
    desktop: desktop,
  );
  if (confirmed != true || !context.mounted) return;

  await context.read<PresetProvider>().create(preset);
  if (!context.mounted) return;
  showAppSnackBar(
    context,
    message: l10n.presetImportSuccess,
    type: NotificationType.success,
  );
}

Future<bool?> _showPreview(
  BuildContext context, {
  required ChatPreset preset,
  required StImportResult result,
  required bool desktop,
}) {
  final child = _PresetImportPreview(preset: preset, result: result);
  if (desktop) {
    return showAppDialog<bool>(context, maxWidth: 560, child: child);
  }
  return showFormSheet<bool>(context, builder: (_) => child);
}

class _PresetImportPreview extends StatelessWidget {
  const _PresetImportPreview({required this.preset, required this.result});

  final ChatPreset preset;
  final StImportResult result;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final samplerSummary = presetSamplerSummary(preset.samplers);
    final warnings = {...preset.warnings, ...result.warnings}.toList();
    final unsupported = {
      ...preset.unsupportedFields,
      ...result.unsupportedFields,
    }.toList();

    return FormSheet(
      title: l10n.presetImportTitle,
      actions: Row(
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
              icon: Lucide.Download,
              label: l10n.presetImportConfirm,
              backgroundColor: cs.primary,
              onTap: () => Navigator.of(context).pop(true),
            ),
          ),
        ],
      ),
      children: [
        Text(
          preset.name,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          presetFormatLabel(preset.importFormat),
          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        _InfoRow(
          label: l10n.presetDetailPrompts,
          value: presetPromptsSummary(preset),
        ),
        if (samplerSummary.isNotEmpty)
          _InfoRow(label: l10n.presetDetailSamplers, value: samplerSummary),
        if (preset.absolutePromptCount > 0)
          _InfoRow(
            label: l10n.presetDetailDepth,
            value: '${preset.absolutePromptCount}',
          ),
        if (warnings.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            l10n.presetDetailWarnings,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          for (final warning in warnings.take(6))
            Text(
              '• $warning',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
        ],
        if (unsupported.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            l10n.presetDetailUnsupported,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            unsupported.take(12).join(', '),
            style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          l10n.presetChangedCacheHint,
          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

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
