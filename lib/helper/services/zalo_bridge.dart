import 'package:flutter_core/helper/services/zalo_bridge_stub.dart'
    if (dart.library.js_interop) 'package:flutter_core/helper/services/zalo_bridge_web.dart';

class ZaloBridgeMessage {
  final String id;
  final String senderName;
  final String text;
  final String time;
  final bool fromZalo;

  const ZaloBridgeMessage({
    required this.id,
    required this.senderName,
    required this.text,
    required this.time,
    required this.fromZalo,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'senderName': senderName,
        'text': text,
        'time': time,
        'fromZalo': fromZalo,
      };

  factory ZaloBridgeMessage.fromJson(Map<String, dynamic> json) {
    return ZaloBridgeMessage(
      id: json['id'] as String? ?? '',
      senderName: json['senderName'] as String? ?? 'Nguyễn Tín',
      text: json['text'] as String? ?? '',
      time: json['time'] as String? ?? '',
      fromZalo: json['fromZalo'] as bool? ?? true,
    );
  }
}

class ZaloBridge {
  ZaloBridge._();

  static final ZaloBridge instance = ZaloBridge._();
  final ZaloBridgeImpl _impl = ZaloBridgeImpl();

  Stream<List<ZaloBridgeMessage>> get messagesStream => _impl.messagesStream;

  List<ZaloBridgeMessage> loadMessages() => _impl.loadMessages();

  void sendMessage(ZaloBridgeMessage message) => _impl.sendMessage(message);

  void clearMessages() => _impl.clearMessages();
}
