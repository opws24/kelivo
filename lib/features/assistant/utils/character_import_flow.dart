import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/assistant_tag.dart';
import '../../../core/models/character_card.dart';
import '../../../core/models/preset_message.dart';
import '../../../core/models/world_book.dart';
import '../../../core/providers/assistant_provider.dart';
import '../../../core/providers/tag_provider.dart';
import '../../../core/providers/user_provider.dart';
import '../../../core/providers/world_book_provider.dart';
import '../../../core/services/sillytavern/character_card_mapping.dart';
import '../../../core/services/sillytavern/character_card_parser.dart';
import '../../../core/services/sillytavern/lorebook_import_parser.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/form_sheet.dart';
import '../../../shared/widgets/ios_tile_button.dart';
import '../../../shared/widgets/snackbar.dart';
import '../../../theme/app_font_weights.dart';
import '../../settings/widgets/custom_theme_widgets.dart';
import '../../../utils/app_directories.dart';

Future<void> importCharacterCardFromFile(
  BuildContext context, {
  bool desktop = false,
}) async {
  final l10n = AppLocalizations.of(context)!;
  FilePickerResult? picked;
  try {
    picked = await FilePicker.platform.pickFiles(
      allowMultiple: false,
      type: FileType.custom,
      allowedExtensions: const ['png', 'json'],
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

  final parsed = parseCharacterCardBytes(bytes);
  if (parsed == null || parsed.card.name.trim().isEmpty) {
    if (context.mounted) {
      showAppSnackBar(
        context,
        message: l10n.characterImportFailed,
        type: NotificationType.error,
      );
    }
    return;
  }

  if (!context.mounted) return;
  final confirmed = await _showPreview(
    context,
    card: parsed.card,
    avatarBytes: parsed.avatarBytes,
    desktop: desktop,
  );
  if (confirmed != true || !context.mounted) return;

  await _createAssistant(context, parsed);
}

Future<void> _createAssistant(
  BuildContext context,
  CharacterCardParseResult parsed,
) async {
  final l10n = AppLocalizations.of(context)!;
  final card = parsed.card;
  final assistantProvider = context.read<AssistantProvider>();
  final user = context.read<UserProvider>();
  final tagProvider = context.read<TagProvider>();
  final worldBooks = context.read<WorldBookProvider>();

  final id = await assistantProvider.addAssistant(name: card.name.trim());
  final base = assistantProvider.getById(id);
  if (base == null) return;

  String? avatarPath;
  final avatarBytes = parsed.avatarBytes;
  if (avatarBytes != null) {
    final directory = await AppDirectories.getAvatarsDirectory();
    await directory.create(recursive: true);
    final file = File('${directory.path}/character_$id.png');
    await file.writeAsBytes(avatarBytes, flush: true);
    avatarPath = file.path;
  }

  final presetMessages = card.firstMes.trim().isEmpty
      ? base.presetMessages
      : <PresetMessage>[
          PresetMessage(role: 'assistant', content: card.firstMes),
        ];
  await assistantProvider.updateAssistant(
    base.copyWith(
      systemPrompt: composeCharacterCardSystemPrompt(card, userName: user.name),
      characterCard: card,
      avatar: avatarPath,
      regexRules: [...base.regexRules, ...mapCharacterCardRegexScripts(card)],
      presetMessages: presetMessages,
    ),
  );

  if (card.tags.isNotEmpty) {
    await tagProvider.loaded;
    final tagName = card.tags.first.trim();
    if (tagName.isNotEmpty) {
      AssistantTag? existing;
      for (final tag in tagProvider.tags) {
        if (tag.name == tagName) {
          existing = tag;
          break;
        }
      }
      final tagId = existing?.id ?? await tagProvider.createTag(tagName);
      await tagProvider.assignAssistantToTag(id, tagId);
    }
  }

  final characterBook = card.characterBook;
  if (characterBook != null) {
    final imported = parseLorebookJson(
      characterBook,
      fileName: '${card.name} lorebook',
    );
    if (imported != null) {
      await worldBooks.initialize();
      final book = _normalizeBook(
        imported.book,
        worldBooks.books.map((item) => item.id).toSet(),
      );
      await worldBooks.addBook(book);
      await worldBooks.setActiveBookIds([
        ...worldBooks.activeBookIdsFor(id),
        book.id,
      ], assistantId: id);
    }
  }

  if (!context.mounted) return;
  showAppSnackBar(
    context,
    message: '${l10n.characterImportSuccess}: ${card.name}',
    type: NotificationType.success,
  );
}

WorldBook _normalizeBook(WorldBook book, Set<String> existingBookIds) {
  var bookId = book.id.trim();
  if (bookId.isEmpty || existingBookIds.contains(bookId)) {
    bookId = const Uuid().v4();
  }
  final seen = <String>{};
  final entries = <WorldBookEntry>[];
  for (final entry in book.entries) {
    var entryId = entry.id.trim();
    if (entryId.isEmpty || !seen.add(entryId)) {
      entryId = const Uuid().v4();
    }
    entries.add(entry.copyWith(id: entryId));
  }
  return book.copyWith(id: bookId, entries: entries);
}

Future<bool?> _showPreview(
  BuildContext context, {
  required CharacterCard card,
  required Uint8List? avatarBytes,
  required bool desktop,
}) {
  final child = _CharacterCardPreview(card: card, avatarBytes: avatarBytes);
  if (desktop) {
    return showAppDialog<bool>(context, maxWidth: 620, child: child);
  }
  return showFormSheet<bool>(context, builder: (_) => child);
}

class _CharacterCardPreview extends StatelessWidget {
  const _CharacterCardPreview({required this.card, required this.avatarBytes});

  final CharacterCard card;
  final Uint8List? avatarBytes;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final lorebookEntries = card.characterBook?['entries'];
    final lorebookCount = lorebookEntries is List ? lorebookEntries.length : 0;
    final description = card.description.replaceAll('\n', ' ').trim();

    return FormSheet(
      title: l10n.characterImportTitle,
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
              icon: Lucide.User,
              label: l10n.characterImportConfirm,
              backgroundColor: cs.primary,
              onTap: () => Navigator.of(context).pop(true),
            ),
          ),
        ],
      ),
      children: [
        Row(
          children: [
            if (avatarBytes != null)
              ClipOval(
                child: Image.memory(
                  avatarBytes!,
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                ),
              )
            else
              CircleAvatar(
                radius: 24,
                backgroundColor: cs.primary.withValues(alpha: 0.12),
                child: Text(
                  card.name.isEmpty ? '?' : card.name.substring(0, 1),
                  style: TextStyle(
                    color: cs.primary,
                    fontWeight: AppFontWeights.semibold,
                  ),
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    card.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: AppFontWeights.semibold,
                    ),
                  ),
                  if (card.creator.isNotEmpty)
                    Text(
                      card.creator,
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
          ],
        ),
        if (description.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            description.length <= 240
                ? description
                : '${description.substring(0, 240)}…',
            style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 12),
        if (card.tags.isNotEmpty)
          _InfoRow(
            label: l10n.characterImportTags,
            value: card.tags.join(', '),
          ),
        _InfoRow(
          label: l10n.characterImportGreeting,
          value: card.firstMes.trim().isEmpty
              ? '—'
              : card.firstMes.replaceAll('\n', ' ').trim(),
        ),
        if (card.alternateGreetings.isNotEmpty)
          _InfoRow(
            label: l10n.characterImportAlternateGreetings,
            value: '${card.alternateGreetings.length}',
          ),
        if (card.regexScripts.isNotEmpty)
          _InfoRow(
            label: l10n.characterImportRegexCount,
            value: '${card.regexScripts.length}',
          ),
        if (lorebookCount > 0)
          _InfoRow(
            label: l10n.characterImportLorebookCount,
            value: '$lorebookCount',
          ),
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
            width: 130,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
