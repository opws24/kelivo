import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/preset/chat_preset.dart';
import '../../../core/models/preset/preset_prompt_block.dart';
import '../../../core/providers/preset_provider.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/ios_form_text_field.dart';
import '../../../shared/widgets/ios_switch.dart';
import '../../../shared/widgets/ios_tactile.dart';
import '../../../shared/widgets/ios_tile_button.dart';
import '../../../shared/widgets/section_card.dart';
import '../../../shared/widgets/snackbar.dart';
import '../../../theme/app_font_weights.dart';
import '../../settings/widgets/custom_theme_widgets.dart';

/// Creates or edits one prompt block inside a preset.
///
/// Imported presets carry far more blocks than the active prompt order; editing
/// them is the only way to inspect and tune what actually reaches the model.
class PresetPromptEditPage extends StatefulWidget {
  const PresetPromptEditPage({super.key, required this.presetId, this.blockId});

  final String presetId;

  /// Null when creating a new block.
  final String? blockId;

  @override
  State<PresetPromptEditPage> createState() => _PresetPromptEditPageState();
}

class _PresetPromptEditPageState extends State<PresetPromptEditPage> {
  late final PresetProvider _provider;
  late final TextEditingController _nameController;
  late final TextEditingController _contentController;

  PresetPromptBlock? _block;
  PresetPromptRole _role = PresetPromptRole.system;
  bool _enabled = true;
  bool _saving = false;

  bool get _isNew => widget.blockId == null;

  @override
  void initState() {
    super.initState();
    _provider = context.read<PresetProvider>();
    final preset = _provider.byId(widget.presetId);
    final blockId = widget.blockId;
    if (blockId != null && preset != null) {
      for (final block in preset.prompts) {
        if (block.id == blockId) {
          _block = block;
          break;
        }
      }
    }
    _nameController = TextEditingController(text: _block?.name ?? '');
    _contentController = TextEditingController(text: _block?.content ?? '');
    _role = _block?.role ?? PresetPromptRole.system;
    _enabled = _block?.enabled ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final preset = context.watch<PresetProvider>().byId(widget.presetId);
    if (preset == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.presetNotFound)),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isNew ? l10n.presetPromptNewTitle : l10n.presetPromptEditTitle,
        ),
        actions: [
          IosIconButton(
            icon: Lucide.Check,
            tooltip: l10n.presetPromptSave,
            onTap: _saving ? null : () => _save(preset),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          SectionCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IosFormTextField(
                  label: l10n.presetPromptName,
                  controller: _nameController,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.presetPromptRole,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                    DropdownButton<PresetPromptRole>(
                      value: _role,
                      underline: const SizedBox.shrink(),
                      borderRadius: BorderRadius.circular(12),
                      items: [
                        for (final role in PresetPromptRole.values)
                          DropdownMenuItem(
                            value: role,
                            child: Text(_roleLabel(l10n, role)),
                          ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _role = value);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.presetPromptEnabled,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                    IosSwitch(
                      value: _enabled,
                      onChanged: (value) => setState(() => _enabled = value),
                    ),
                  ],
                ),
                if (!_isNew && (_block?.identifier.isNotEmpty ?? false)) ...[
                  const SizedBox(height: 8),
                  Text(
                    _block!.identifier,
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.presetPromptContent,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: AppFontWeights.semibold,
                  ),
                ),
                const SizedBox(height: 8),
                IosFormTextField(
                  label: l10n.presetPromptContent,
                  controller: _contentController,
                  inlineLabel: false,
                  maxLines: 14,
                  minLines: 8,
                  keyboardType: TextInputType.multiline,
                ),
              ],
            ),
          ),
          if (!_isNew) ...[
            const SizedBox(height: 20),
            IosTileButton(
              icon: Lucide.Trash2,
              label: l10n.presetPromptDeleteTitle,
              backgroundColor: Theme.of(context).colorScheme.error,
              enabled: !_saving,
              onTap: () {
                if (_saving) return;
                _delete(preset);
              },
            ),
          ],
        ],
      ),
    );
  }

  String _roleLabel(AppLocalizations l10n, PresetPromptRole role) {
    return switch (role) {
      PresetPromptRole.system => l10n.presetRoleSystem,
      PresetPromptRole.user => l10n.presetRoleUser,
      PresetPromptRole.assistant => l10n.presetRoleAssistant,
    };
  }

  Future<void> _save(ChatPreset preset) async {
    final content = _contentController.text;
    final name = _nameController.text.trim();
    final next = List<PresetPromptBlock>.of(preset.prompts);
    if (_isNew) {
      var order = 0;
      if (preset.prompts.isNotEmpty) {
        order = preset.prompts
            .map((block) => block.order)
            .reduce((left, right) => left < right ? left : right);
      }
      next.add(
        PresetPromptBlock(
          identifier: const Uuid().v4(),
          name: name,
          content: content,
          role: _role,
          enabled: _enabled,
          // New blocks lead the relative prompt list, matching SillyTavern's
          // prompt manager, which unshifts newly added prompts.
          order: order - 1,
        ),
      );
    } else {
      final index = next.indexWhere((block) => block.id == _block!.id);
      if (index < 0) return;
      next[index] = next[index].copyWith(
        name: name,
        content: content,
        role: _role,
        enabled: _enabled,
      );
    }

    setState(() => _saving = true);
    await _provider.update(preset.copyWith(prompts: next));
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: AppLocalizations.of(context)!.presetChangedCacheHint,
      type: NotificationType.info,
    );
    Navigator.of(context).pop();
  }

  Future<void> _delete(ChatPreset preset) async {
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
              l10n.presetPromptDeleteTitle,
              style: TextStyle(
                fontSize: 16,
                fontWeight: AppFontWeights.semibold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.presetPromptDeleteConfirm,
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
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    final next = [
      for (final block in preset.prompts)
        if (block.id != _block!.id) block,
    ];
    await _provider.update(preset.copyWith(prompts: next));
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: l10n.presetChangedCacheHint,
      type: NotificationType.info,
    );
    Navigator.of(context).pop();
  }
}
