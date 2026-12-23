import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter_core/helper/services/zalo_bridge.dart';

@JS('BroadcastChannel')
extension type _BroadcastChannel._(JSObject _) implements JSObject {
  external factory _BroadcastChannel(String name);
  external void postMessage(JSAny? message);
  external set onmessage(JSFunction? handler);
}

@JS('localStorage')
external _Storage get _localStorage;

extension type _Storage._(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
  external void removeItem(String key);
}

@JS('window')
external _Window get _window;

extension type _Window._(JSObject _) implements JSObject {
  external void addEventListener(String type, JSFunction listener);
}

class ZaloBridgeImpl {
  static const _storageKey = 'paia_zalo_messages_v1';
  static const _thinkingKey = 'paia_zalo_ai_thinking_v1';
  static const _channelName = 'paia_zalo_realtime_channel';

  final _controller = StreamController<List<ZaloBridgeMessage>>.broadcast();
  final _thinkingController = StreamController<bool>.broadcast();
  late final _BroadcastChannel _channel;

  ZaloBridgeImpl() {
    _channel = _BroadcastChannel(_channelName);
    _channel.onmessage = ((JSAny? _) {
      _controller.add(loadMessages());
      _thinkingController.add(isAiThinking());
    }).toJS;

    _window.addEventListener(
      'storage',
      ((JSAny? _) {
        _controller.add(loadMessages());
        _thinkingController.add(isAiThinking());
      }).toJS,
    );
  }

  Stream<List<ZaloBridgeMessage>> get messagesStream => _controller.stream;
  Stream<bool> get aiThinkingStream => _thinkingController.stream;

  bool isAiThinking() => _localStorage.getItem(_thinkingKey) == '1';

  void setAiThinking(bool thinking) {
    if (thinking) {
      _localStorage.setItem(_thinkingKey, '1');
    } else {
      _localStorage.removeItem(_thinkingKey);
    }
    _channel.postMessage('thinking'.toJS);
    _thinkingController.add(thinking);
  }

  List<ZaloBridgeMessage> loadMessages() {
    try {
      final raw = _localStorage.getItem(_storageKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((e) => ZaloBridgeMessage.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  void sendMessage(ZaloBridgeMessage message) {
    final current = List<ZaloBridgeMessage>.from(loadMessages())..add(message);
    _localStorage.setItem(
      _storageKey,
      jsonEncode(current.map((e) => e.toJson()).toList()),
    );
    _channel.postMessage('sync'.toJS);
    _controller.add(List.unmodifiable(current));
  }

  void clearMessages() {
    _localStorage.removeItem(_storageKey);
    _localStorage.removeItem(_thinkingKey);
    _channel.postMessage('clear'.toJS);
    _thinkingController.add(false);
    _controller.add(const []);
  }
}
