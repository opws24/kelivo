import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/tavern/models/tavern_card.dart';
import '../../../core/tavern/providers/tavern_panel_controller.dart';
import '../../../l10n/app_localizations.dart';

/// One live frontend card embedded in its assistant message.
///
/// The WebView is created lazily when the row comes on screen and is kept while
/// the row stays in the list's cache window. Scrolled-away rows are disposed by
/// the list, which bounds the number of live WebViews.
class TavernInlineCard extends StatefulWidget {
  const TavernInlineCard({
    super.key,
    required this.controller,
    required this.card,
    this.scrollController,
    this.initialHeight = defaultHeight,
    this.maxHeightFactor = 0.85,
    this.onHeightChanged,
  });

  static const double defaultHeight = 280;

  final TavernPanelController controller;
  final TavernCard card;
  final ScrollController? scrollController;
  final double initialHeight;
  final double maxHeightFactor;
  final ValueChanged<double>? onHeightChanged;

  @override
  State<TavernInlineCard> createState() => _TavernInlineCardState();
}

class _TavernInlineCardState extends State<TavernInlineCard> {
  WebViewController? _web;
  int? _bridgeId;
  double? _height;
  double? _reportedHeight;
  bool _started = false;
  bool _ready = false;
  bool _error = false;
  String? _loadedHtml;
  int _lastStateRevision = -1;
  int _lastMvuEpoch = -1;
  Timer? _scrollSettle;
  Future<void> _bridgeQueue = Future<void>.value();
  int _loadId = 0;

  double _dragDy = 0;
  double _dragDx = 0;
  bool _dragging = false;

  bool get _contentScrollable =>
      _reportedHeight != null &&
      _height != null &&
      _reportedHeight! > _height! + 1;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    widget.scrollController?.addListener(_onScroll);
    _lastStateRevision = widget.controller.stateRevision;
    _lastMvuEpoch = widget.controller.mvuEpoch;
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeStart());
  }

  @override
  void didUpdateWidget(covariant TavernInlineCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_onScroll);
      widget.scrollController?.addListener(_onScroll);
    }
    if (oldWidget.card.key != widget.card.key ||
        oldWidget.card.html != widget.card.html) {
      _restart();
    }
  }

  @override
  void dispose() {
    _scrollSettle?.cancel();
    widget.controller.removeListener(_onControllerChanged);
    widget.scrollController?.removeListener(_onScroll);
    final bridgeId = _bridgeId;
    if (bridgeId != null) {
      widget.controller.unregisterBridge(bridgeId);
    }
    final web = _web;
    _web = null;
    if (web != null) {
      // Stop timers/animations as soon as the row leaves the cache window.
      unawaited(web.loadRequest(Uri.parse('about:blank')).catchError((_) {}));
    }
    super.dispose();
  }

  void _onScroll() {
    if (_started) return;
    // A fling mounts many rows for a few frames. Wait until scrolling settles
    // before creating WebViews for the ones that stayed on screen.
    _scrollSettle?.cancel();
    _scrollSettle = Timer(const Duration(milliseconds: 140), _maybeStart);
  }

  void _onControllerChanged() {
    final controller = widget.controller;
    if (!_started) {
      _maybeStart();
      return;
    }
    final revision = controller.stateRevision;
    if (revision != _lastStateRevision) {
      _lastStateRevision = revision;
      final bridgeId = _bridgeId;
      if (bridgeId != null) {
        // The bridge is per view; asking the controller to re-register would
        // lose the pending resolver map, so send the new state directly.
        _pushState();
      }
    }
    final epoch = controller.mvuEpoch;
    if (epoch != _lastMvuEpoch) {
      _lastMvuEpoch = epoch;
      if (_started) unawaited(_load(reload: true));
    }
  }

  Future<void> _pushState() async {
    final bridgeId = _bridgeId;
    if (bridgeId == null) return;
    await widget.controller.updateBridgeState(bridgeId);
  }

  void _maybeStart() {
    if (!mounted || _started) return;
    if (!widget.controller.stateReady) return;
    if (!_isOnScreen()) return;
    unawaited(_load());
  }

  bool _isOnScreen() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    final origin = box.localToGlobal(Offset.zero);
    final rect = origin & box.size;
    final size = MediaQuery.sizeOf(context);
    final visible = Offset.zero & size;
    return rect.overlaps(visible);
  }

  Future<void> _restart() async {
    _started = false;
    _ready = false;
    _error = false;
    _loadedHtml = null;
    _height = null;
    _reportedHeight = null;
    if (mounted) setState(() {});
    _maybeStart();
  }

  Future<void> _load({bool reload = false}) async {
    if (!mounted) return;
    if (!reload && _started) return;
    final controller = widget.controller;
    if (!controller.stateReady) return;
    final loadId = ++_loadId;
    _lastStateRevision = controller.stateRevision;
    _lastMvuEpoch = controller.mvuEpoch;
    _started = true;
    if (!_ready && mounted) {
      setState(() {
        _error = false;
      });
    }
    final startedAt = DateTime.now();
    try {
      final html = await controller.buildCardHtml(widget.card);
      if (!mounted || loadId != _loadId) return;
      if (html == null) {
        _started = false;
        return;
      }
      if (_loadedHtml == html && _web != null) {
        _ready = true;
        if (mounted) setState(() {});
        return;
      }
      final web = _ensureWebView();
      _loadedHtml = html;
      if (mounted) {
        setState(() {
          _error = false;
          _ready = false;
        });
      }
      await web.loadHtmlString(html);
      final buildMs = DateTime.now().difference(startedAt).inMilliseconds;
      controller.log(
        '[inline] ${widget.card.key} html=${html.length}B build=${buildMs}ms',
      );
    } catch (error, stack) {
      controller.log('[inline] ${widget.card.key} load failed: $error\n$stack');
      if (!mounted || loadId != _loadId) return;
      setState(() {
        _error = true;
        _ready = false;
      });
      _started = false;
    }
  }

  WebViewController _ensureWebView() {
    final existing = _web;
    if (existing != null) return existing;
    final web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..addJavaScriptChannel(
        'TavernBridge',
        onMessageReceived: (message) {
          final id = _bridgeId;
          if (id == null) return;
          // Fill/send and variable writes must reach Dart in the order the card
          // issued them; the channel callbacks themselves are not serialized.
          _bridgeQueue = _bridgeQueue
              .then(
                (_) =>
                    widget.controller.handleBridgeMessage(id, message.message),
              )
              .catchError((Object error, StackTrace stack) {
                widget.controller.log(
                  '[card:${widget.card.key}] bridge failed: $error\n$stack',
                );
              });
        },
      )
      ..addJavaScriptChannel(
        'TavernHeight',
        onMessageReceived: (message) {
          final value = double.tryParse(message.message);
          if (value != null) _onHeight(value);
        },
      )
      ..setOnConsoleMessage((message) {
        if (message.level == JavaScriptLogLevel.error) {
          widget.controller.log('[card:${widget.card.key}] ${message.message}');
        }
      })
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
          onPageFinished: (_) {
            if (!mounted) return;
            setState(() {
              _ready = true;
            });
          },
        ),
      );
    _web = web;
    _bridgeId = widget.controller.registerBridge(web.runJavaScript);
    return web;
  }

  void _onHeight(double raw) {
    if (!mounted || raw <= 0) return;
    final maxHeight = math.max(
      220.0,
      MediaQuery.sizeOf(context).height * widget.maxHeightFactor,
    );
    _reportedHeight = raw;
    final next = raw.clamp(48.0, maxHeight).toDouble();
    final previous = _height;
    if (previous != null && (previous - next).abs() < 1) {
      if (!_ready && mounted) setState(() => _ready = true);
      return;
    }
    setState(() {
      _height = next;
      // The height probe only runs after the document exists, so it is also a
      // reliable fallback when onPageFinished is late.
      _ready = true;
    });
    widget.onHeightChanged?.call(next);
  }

  void _onPointerDown(PointerDownEvent event) {
    _dragging = true;
    _dragDy = 0;
    _dragDx = 0;
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_dragging || _contentScrollable) return;
    _dragDy += event.delta.dy;
    _dragDx += event.delta.dx;
    if (_dragDy.abs() < 6 || _dragDy.abs() <= _dragDx.abs()) return;
    final scroll = widget.scrollController;
    if (scroll == null || !scroll.hasClients) return;
    try {
      final position = scroll.position;
      final target = (position.pixels - event.delta.dy).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      position.jumpTo(target);
    } catch (_) {
      // The list can detach while the gesture is still in flight.
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    _dragging = false;
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _dragging = false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final height = _height ?? widget.initialHeight;
    final web = _web;
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (web != null)
            Listener(
              onPointerDown: _onPointerDown,
              onPointerMove: _onPointerMove,
              onPointerUp: _onPointerUp,
              onPointerCancel: _onPointerCancel,
              child: WebViewWidget(controller: web),
            ),
          if (web == null || !_ready)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: _error
                      ? Text(
                          l10n?.tavernCardLoadFailed ?? 'Frontend card error',
                          style: theme.textTheme.bodySmall,
                        )
                      : _started
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
