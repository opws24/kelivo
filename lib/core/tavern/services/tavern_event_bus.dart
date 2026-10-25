import 'dart:async';

enum TavernEventType {
  chatChanged,
  messageSent,
  messageReceived,
  messageUpdated,
  messageDeleted,
  generationStarted,
  generationEnded,
  generationStopped,
}

class TavernEvent {
  const TavernEvent({
    required this.type,
    this.conversationId,
    this.messageId,
    this.data = const <String, dynamic>{},
  });

  final TavernEventType type;
  final String? conversationId;
  final String? messageId;
  final Map<String, dynamic> data;
}

/// Internal event bridge between Kelivo's chat pipeline and the Tavern panel.
///
/// P1 only needs these broadcasts for the panel and MVU; user scripts will
/// subscribe through the WebView bridge in P2.
class TavernEventBus {
  TavernEventBus();

  static final TavernEventBus instance = TavernEventBus();

  final StreamController<TavernEvent> _controller =
      StreamController<TavernEvent>.broadcast();

  Stream<TavernEvent> get stream => _controller.stream;

  void emit(TavernEvent event) {
    if (_controller.isClosed) return;
    _controller.add(event);
  }

  void chatChanged(String conversationId) {
    emit(
      TavernEvent(
        type: TavernEventType.chatChanged,
        conversationId: conversationId,
      ),
    );
  }

  Future<void> dispose() => _controller.close();
}
