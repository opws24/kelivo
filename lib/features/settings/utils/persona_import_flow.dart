import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/memory_entry.dart';
import '../../../core/providers/memory_provider_v2.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/services/sillytavern/persona_import_parser.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/form_sheet.dart';
import '../../../shared/widgets/ios_tile_button.dart';
import '../../../shared/widgets/snackbar.dart';
import '../widgets/custom_theme_widgets.dart';

Future<void> importPersonaFromFile(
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

  PersonaImportResult? parsed;
  try {
    final decoded = jsonDecode(utf8.decode(bytes, allowMalformed: true));
    if (decoded is Map) {
      parsed = parsePersonaSettingsJson(decoded.cast<String, dynamic>());
    }
  } catch (_) {
    parsed = null;
  }
  if (parsed == null) {
    if (context.mounted) {
      showAppSnackBar(
        context,
        message: l10n.personaImportFailed,
        type: NotificationType.error,
      );
    }
    return;
  }

  if (!context.mounted) return;
  final persona = parsed.personas.length == 1
      ? parsed.personas.single
      : await _pickPersona(context, parsed, desktop: desktop);
  if (persona == null || !context.mounted) return;

  final user = context.read<UserProvider>();
  MemoryProviderV2? memory;
  try {
    memory = context.read<MemoryProviderV2>();
  } catch (_) {}
  await user.setName(persona.name);
  await user.setPersona(
    description: persona.description,
    position: persona.position,
    depth: persona.depth,
    role: persona.role,
  );
  try {
    await memory?.putProfileField(
      'preferred_name',
      persona.name,
      MemorySource.manual,
    );
  } catch (_) {}

  if (!context.mounted) return;
  showAppSnackBar(
    context,
    message: l10n.personaImportSuccess,
    type: NotificationType.success,
  );
}

Future<StPersona?> _pickPersona(
  BuildContext context,
  PersonaImportResult result, {
  required bool desktop,
}) {
  final child = _PersonaPicker(result: result);
  if (desktop) {
    return showAppDialog<StPersona>(context, maxWidth: 520, child: child);
  }
  return showFormSheet<StPersona>(context, builder: (_) => child);
}

class _PersonaPicker extends StatelessWidget {
  const _PersonaPicker({required this.result});

  final PersonaImportResult result;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return FormSheet(
      title: l10n.personaImportPick,
      children: [
        for (final persona in result.personas) ...[
          IosTileButton(
            icon: Lucide.User,
            label: persona.title.isEmpty
                ? persona.name
                : '${persona.name} · ${persona.title}',
            backgroundColor: persona.avatarFile == result.activeAvatarFile
                ? cs.primary
                : null,
            onTap: () => Navigator.of(context).pop(persona),
          ),
          const SizedBox(height: 8),
        ],
        Text(
          l10n.personaImportAvatarHint,
          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}
