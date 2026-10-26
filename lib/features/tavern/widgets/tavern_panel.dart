import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/tavern/providers/tavern_panel_controller.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../pages/tavern_card_fullscreen_page.dart';
import '../pages/tavern_settings_page.dart';
import 'tavern_variable_viewer.dart';
import 'tavern_webview.dart';

/// Collapsible panel shown directly above the chat input.
class TavernPanel extends StatelessWidget {
  const TavernPanel({super.key, required this.controller, this.onSendText});

  final TavernPanelController controller;
  final Future<void> Function(String text)? onSendText;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        if (!controller.visible) return const SizedBox.shrink();
        final l10n = AppLocalizations.of(context)!;
        final theme = Theme.of(context);
        final card = controller.currentCard;
        return Material(
          color: theme.colorScheme.surfaceContainerLow,
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: theme.dividerColor.withValues(alpha: 0.5),
                ),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: TavernPanelController.headerHeight,
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      Icon(
                        Lucide.Sparkles,
                        size: 18,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildTitle(
                          context,
                          card?.title ?? l10n.tavernPanelTitle,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: l10n.tavernPanelRefresh,
                        onPressed: () => unawaited(controller.refresh()),
                        icon: const Icon(Lucide.RefreshCw, size: 18),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: l10n.tavernVariablesTitle,
                        onPressed: () =>
                            showTavernVariableViewer(context, controller),
                        icon: const Icon(Lucide.Braces, size: 18),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: l10n.tavernPanelFullscreen,
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => TavernCardFullscreenPage(
                                controller: controller,
                                onSendText: onSendText,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Lucide.Maximize2, size: 18),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: l10n.tavernPanelSettings,
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  TavernSettingsPage(controller: controller),
                            ),
                          );
                        },
                        icon: const Icon(Lucide.Settings, size: 18),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: controller.expanded
                            ? l10n.tavernPanelCollapse
                            : l10n.tavernPanelExpand,
                        onPressed: () =>
                            controller.setExpanded(!controller.expanded),
                        icon: Icon(
                          controller.expanded
                              ? Lucide.ChevronDown
                              : Lucide.ChevronUp,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                  ),
                ),
                if (controller.expanded)
                  SizedBox(
                    height: controller.panelHeight,
                    width: double.infinity,
                    child: TavernWebView(
                      controller: controller,
                      onSendText: onSendText,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTitle(BuildContext context, String title) {
    final cards = controller.cards;
    if (cards.length <= 1) {
      return Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleSmall,
      );
    }
    final current = controller.selectedCardIndex + 1;
    return PopupMenuButton<int>(
      tooltip: title,
      onSelected: controller.selectCard,
      itemBuilder: (context) => [
        for (var index = cards.length - 1; index >= 0; index--)
          PopupMenuItem<int>(
            value: index,
            child: Text(
              cards[index].title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      child: Row(
        children: [
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '$current/${cards.length}',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const Icon(Lucide.ChevronDown, size: 14),
        ],
      ),
    );
  }
}
