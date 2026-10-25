import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/tavern/providers/tavern_panel_controller.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../utils/platform_utils.dart';

Future<void> showTavernVariableViewer(
  BuildContext context,
  TavernPanelController controller,
) {
  final l10n = AppLocalizations.of(context)!;
  final child = _VariableViewer(controller: controller);
  if (PlatformUtils.isDesktop) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.tavernVariablesTitle),
        content: SizedBox(width: 520, height: 420, child: child),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.tavernVariablesTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Lucide.X),
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).closeButtonTooltip,
                  ),
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    ),
  );
}

class _VariableViewer extends StatelessWidget {
  const _VariableViewer({required this.controller});

  final TavernPanelController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final variables = controller.state['variables'];
        final map = variables is Map ? variables : const <String, dynamic>{};
        final scopes = <(String, Object?)>[
          ('message', map['message']),
          ('chat', map['chat']),
          ('character', map['character']),
          ('preset', map['preset']),
          ('global', map['global']),
        ];
        final nonEmpty = scopes.where(
          (scope) => scope.$2 is Map && (scope.$2 as Map).isNotEmpty,
        );
        if (nonEmpty.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l10n.tavernVariablesEmpty),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            for (final (name, value) in nonEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 12),
                initiallyExpanded: name == 'message',
                title: Text(name),
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: SelectableText(
                      const JsonEncoder.withIndent('  ').convert(value),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }
}
