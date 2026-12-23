import 'package:flutter_core/helper/services/zalo_bridge_stub.dart'
    if (dart.library.js_interop) 'package:flutter_core/helper/services/zalo_bridge_web.dart';

class ZaloBridgeMessage {
  final String id;
  final String senderName;
  final String text;
  final String time;
  final bool fromZalo;
  final String kind; // 'text' | 'quote_qr' | 'receipt' | 'confirmed'
  final Map<String, dynamic>? meta;
  final int timestampMs;

  const ZaloBridgeMessage({
    required this.id,
    required this.senderName,
    required this.text,
    required this.time,
    required this.fromZalo,
    this.kind = 'text',
    this.meta,
    this.timestampMs = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'senderName': senderName,
        'text': text,
        'time': time,
        'fromZalo': fromZalo,
        'kind': kind,
        if (meta != null) 'meta': meta,
        if (timestampMs > 0) 'timestampMs': timestampMs,
      };

  factory ZaloBridgeMessage.fromJson(Map<String, dynamic> json) {
    final rawMeta = json['meta'];
    return ZaloBridgeMessage(
      id: json['id'] as String? ?? '',
      senderName: json['senderName'] as String? ?? 'Anh Minh Tuấn',
      text: json['text'] as String? ?? '',
      time: json['time'] as String? ?? '',
      fromZalo: json['fromZalo'] as bool? ?? true,
      kind: json['kind'] as String? ?? 'text',
      meta: rawMeta is Map ? Map<String, dynamic>.from(rawMeta) : null,
      timestampMs: (json['timestampMs'] as num?)?.toInt() ?? 0,
    );
  }
}

class ZaloBridge {
  ZaloBridge._();

  static final ZaloBridge instance = ZaloBridge._();
  final ZaloBridgeImpl _impl = ZaloBridgeImpl();

  Stream<List<ZaloBridgeMessage>> get messagesStream => _impl.messagesStream;

  Stream<bool> get aiThinkingStream => _impl.aiThinkingStream;

  List<ZaloBridgeMessage> loadMessages() => _impl.loadMessages();

  bool isAiThinking() => _impl.isAiThinking();

  void setAiThinking(bool thinking) => _impl.setAiThinking(thinking);

  void sendMessage(ZaloBridgeMessage message) => _impl.sendMessage(message);

  void clearMessages() => _impl.clearMessages();
}
