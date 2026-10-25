import 'package:flutter/material.dart';

import '../../../core/tavern/providers/tavern_panel_controller.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../widgets/tavern_variable_viewer.dart';

class TavernSettingsPage extends StatelessWidget {
  const TavernSettingsPage({super.key, required this.controller});

  final TavernPanelController controller;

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
              if (controller.supported)
                _PanelHeightSlider(controller: controller),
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

class _PanelHeightSlider extends StatefulWidget {
  const _PanelHeightSlider({required this.controller});

  final TavernPanelController controller;

  @override
  State<_PanelHeightSlider> createState() => _PanelHeightSliderState();
}

class _PanelHeightSliderState extends State<_PanelHeightSlider> {
  late double _value = widget.controller.panelHeight.clamp(120, 480).toDouble();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListTile(
      title: Row(
        children: [
          Expanded(child: Text(l10n.tavernSettingsHeight)),
          Text('${_value.round()} px'),
        ],
      ),
      subtitle: Slider(
        value: _value,
        min: 120,
        max: 480,
        divisions: 12,
        label: '${_value.round()} px',
        onChanged: (value) => setState(() => _value = value),
        onChangeEnd: widget.controller.setPanelHeight,
      ),
    );
  }
}
