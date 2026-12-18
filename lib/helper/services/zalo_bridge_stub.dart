import 'dart:async';

import 'package:flutter_core/helper/services/zalo_bridge.dart';

class ZaloBridgeImpl {
  final _controller = StreamController<List<ZaloBridgeMessage>>.broadcast();
  final List<ZaloBridgeMessage> _messages = [];

  Stream<List<ZaloBridgeMessage>> get messagesStream => _controller.stream;

  List<ZaloBridgeMessage> loadMessages() => List.unmodifiable(_messages);

  void sendMessage(ZaloBridgeMessage message) {
    _messages.add(message);
    _controller.add(List.unmodifiable(_messages));
  }

  void clearMessages() {
    _messages.clear();
    _controller.add(const []);
  }
}
