import 'package:flutter/material.dart';

import '../../../core/tavern/providers/tavern_panel_controller.dart';
import '../../../l10n/app_localizations.dart';
import '../widgets/tavern_webview.dart';

class TavernCardFullscreenPage extends StatefulWidget {
  const TavernCardFullscreenPage({
    super.key,
    required this.controller,
    this.onSendText,
  });

  final TavernPanelController controller;
  final Future<void> Function(String text)? onSendText;

  @override
  State<TavernCardFullscreenPage> createState() =>
      _TavernCardFullscreenPageState();
}

class _TavernCardFullscreenPageState extends State<TavernCardFullscreenPage> {
  @override
  void dispose() {
    // Give the embedded panel WebView its bridge back.
    widget.controller.reloadWebView();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.controller.currentCard?.title ?? l10n.tavernPanelTitle,
        ),
      ),
      body: SafeArea(
        child: TavernWebView(
          controller: widget.controller,
          onSendText: widget.onSendText,
        ),
      ),
    );
  }
}
