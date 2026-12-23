import 'dart:async';

import 'package:flutter_core/helper/services/zalo_bridge.dart';

class ZaloBridgeImpl {
  final _controller = StreamController<List<ZaloBridgeMessage>>.broadcast();
  final _thinkingController = StreamController<bool>.broadcast();
  final List<ZaloBridgeMessage> _messages = [];
  bool _isThinking = false;

  Stream<List<ZaloBridgeMessage>> get messagesStream => _controller.stream;
  Stream<bool> get aiThinkingStream => _thinkingController.stream;

  List<ZaloBridgeMessage> loadMessages() => List.unmodifiable(_messages);
  bool isAiThinking() => _isThinking;

  void setAiThinking(bool thinking) {
    _isThinking = thinking;
    _thinkingController.add(thinking);
  }

  void sendMessage(ZaloBridgeMessage message) {
    _messages.add(message);
    _controller.add(List.unmodifiable(_messages));
  }

  void clearMessages() {
    _messages.clear();
    _isThinking = false;
    _thinkingController.add(false);
    _controller.add(const []);
  }
}
