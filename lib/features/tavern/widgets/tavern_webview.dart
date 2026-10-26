import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/tavern/providers/tavern_panel_controller.dart';

/// Long-lived WebView for the current conversation's selected frontend card.
///
/// The controller owns state and MVU; this widget only reloads when the card
/// itself changes. Variable updates arrive through the bridge without a reload.
class TavernWebView extends StatefulWidget {
  const TavernWebView({super.key, required this.controller, this.onSendText});

  final TavernPanelController controller;
  final Future<void> Function(String text)? onSendText;

  @override
  State<TavernWebView> createState() => _TavernWebViewState();
}

class _TavernWebViewState extends State<TavernWebView> {
  WebViewController? _web;
  String? _loadedCardKey;
  int _lastRevision = -1;
  bool _loading = false;

  TavernPanelController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _lastRevision = _controller.webViewRevision;
    _controller.addListener(_onControllerChanged);
    unawaited(_loadCard());
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.detachBridge();
    super.dispose();
  }

  void _onControllerChanged() {
    final key = _controller.currentCard?.key;
    final revision = _controller.webViewRevision;
    if (key != _loadedCardKey || revision != _lastRevision) {
      _loadedCardKey = null;
      _lastRevision = revision;
      unawaited(_loadCard());
    }
  }

  Future<void> _loadCard() async {
    if (_loading) return;
    final key = _controller.currentCard?.key;
    if (key == null || key == _loadedCardKey) return;
    _loading = true;
    try {
      final html = await _controller.buildCurrentCardHtml();
      if (!mounted || html == null) return;
      final web = _ensureWebView();
      _controller.attachBridge(web.runJavaScript, sendText: widget.onSendText);
      _loadedCardKey = key;
      await web.loadHtmlString(html);
    } catch (e, st) {
      _controller.log('[webview] load failed: $e\n$st');
    } finally {
      _loading = false;
    }
  }

  WebViewController _ensureWebView() {
    final existing = _web;
    if (existing != null) return existing;
    final web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..addJavaScriptChannel(
        'TavernBridge',
        onMessageReceived: (message) {
          unawaited(_controller.handleBridgeMessage(message.message));
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri == null) return NavigationDecision.prevent;
            if (uri.scheme == 'about' ||
                uri.scheme == 'data' ||
                uri.scheme == 'blob') {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
        ),
      )
      ..setOnConsoleMessage((message) {
        _controller.log('[js:${message.level.name}] ${message.message}');
      });
    _web = web;
    return web;
  }

  @override
  Widget build(BuildContext context) {
    final web = _web;
    if (web == null) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    return WebViewWidget(controller: web);
  }
}
