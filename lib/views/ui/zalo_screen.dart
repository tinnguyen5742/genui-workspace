import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_core/helper/services/zalo_ai_api_service.dart';
import 'package:flutter_core/helper/services/zalo_bridge.dart';
import 'package:flutter_core/images.dart';

class ZaloScreen extends StatefulWidget {
  const ZaloScreen({super.key});

  @override
  State<ZaloScreen> createState() => _ZaloScreenState();
}

class _ZaloScreenState extends State<ZaloScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _isOaMode = false;
  bool _isFollowed = false;
  bool _hasTyped = false;
  final String _senderName = 'Anh Tư Thủy Sản';

  List<ZaloBridgeMessage> _messages = [];
  final Map<String, bool> _likedMap = {};
  StreamSubscription<List<ZaloBridgeMessage>>? _bridgeSub;

  @override
  void initState() {
    super.initState();
    _syncFromBridge(ZaloBridge.instance.loadMessages());
    _bridgeSub = ZaloBridge.instance.messagesStream.listen(_syncFromBridge);

    _inputController.addListener(() {
      final hasText = _inputController.text.trim().isNotEmpty;
      if (hasText != _hasTyped) {
        setState(() => _hasTyped = hasText);
      }
    });
  }

  void _syncFromBridge(List<ZaloBridgeMessage> items) {
    if (!mounted) return;
    setState(() {
      _messages = List<ZaloBridgeMessage>.from(items);
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _bridgeSub?.cancel();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _nowTime() {
    final now = TimeOfDay.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  void _sendMessage([String? presetText]) {
    final text = (presetText ?? _inputController.text).trim();
    if (text.isEmpty) return;

    ZaloBridge.instance.sendMessage(
      ZaloBridgeMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        senderName: _senderName,
        text: text,
        time: _nowTime(),
        fromZalo: true,
      ),
    );
    if (presetText == null) {
      _inputController.clear();
    }

    _triggerAiAutoReply(text);
  }

  void _sendReceiptImage() {
    ZaloBridge.instance.sendMessage(
      ZaloBridgeMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        senderName: _senderName,
        text: 'Anh chuyển khoản cọc rồi nhé, em kiểm tra giúp anh!',
        time: _nowTime(),
        fromZalo: true,
        kind: 'receipt',
        meta: const {
          'bankName': 'Vietcombank → ACB',
          'receiverAccount': '123456789',
          'receiverName': 'CONG TY TNHH TRAI CA CUU LONG',
          'amount': '25,470,000 đ',
          'content': 'COC SO0128',
          'txCode': 'FT263529918472',
        },
      ),
    );
  }

  Future<void> _triggerAiAutoReply(String customerText) async {
    final result = await ZaloAiApiService.instance.processCustomerMessage(
      customerName: _senderName,
      message: customerText,
    );
    if (!mounted) return;

    ZaloBridge.instance.sendMessage(
      ZaloBridgeMessage(
        id: '${DateTime.now().microsecondsSinceEpoch}_ai',
        senderName: _senderName,
        text: result.replyText,
        time: _nowTime(),
        fromZalo: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffdfe6ee),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isMobile = constraints.maxWidth <= 520;
          final phoneFrame = Container(
            width: isMobile ? constraints.maxWidth : 412,
            height: isMobile ? constraints.maxHeight : double.infinity,
            decoration: isMobile
                ? null
                : BoxDecoration(
                    color: const Color(0xffe2e9f1),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.14),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
            child: Column(
              children: [
                _buildHeader(),
                if (_isOaMode) _buildOaFollowBar(),
                Expanded(child: _buildChatBody()),
                _buildInputBar(),
              ],
            ),
          );

          if (isMobile) return phoneFrame;
          return Center(child: phoneFrame);
        },
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xff0088ff), Color(0xff00aaff)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              IconButton(
                tooltip: _isOaMode
                    ? 'Chuyển sang chat $_senderName'
                    : 'Chuyển sang Trại cá Cửu Long OA',
                onPressed: () => setState(() => _isOaMode = !_isOaMode),
                icon: const Icon(
                  Icons.arrow_back,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => _isOaMode = !_isOaMode),
                  child: _isOaMode
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Flexible(
                                  child: Text(
                                    'Trại cá Cửu Long · OA',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  width: 17,
                                  height: 17,
                                  decoration: const BoxDecoration(
                                    color: Color(0xfff59e0b),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.check,
                                    color: Colors.white,
                                    size: 12,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 1),
                            const Text(
                              'Tài khoản OA',
                              style: TextStyle(
                                color: Color(0xffe0f2fe),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          _senderName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                ),
              ),
              if (!_isOaMode) ...[
                IconButton(
                  onPressed: () {},
                  icon: const Icon(
                    Icons.call_outlined,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                IconButton(
                  onPressed: () {},
                  icon: const Icon(
                    Icons.videocam_outlined,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ],
              IconButton(
                tooltip: 'Xóa lịch sử chat',
                onPressed: ZaloBridge.instance.clearMessages,
                icon: const Icon(
                  Icons.delete_outline,
                  color: Colors.white,
                  size: 22,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOaFollowBar() {
    return InkWell(
      onTap: () => setState(() => _isFollowed = !_isFollowed),
      child: Container(
        height: 44,
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(
            bottom: BorderSide(color: Color(0xffe5e7eb), width: 0.8),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _isFollowed
                  ? Icons.how_to_reg_outlined
                  : Icons.person_add_outlined,
              size: 20,
              color: _isFollowed
                  ? const Color(0xff0088ff)
                  : const Color(0xff374151),
            ),
            const SizedBox(width: 8),
            Text(
              _isFollowed ? 'Đã quan tâm' : 'Quan tâm',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
                color: _isFollowed
                    ? const Color(0xff0088ff)
                    : const Color(0xff1f2937),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatBody() {
    return Container(
      color: const Color(0xffe2e9f1),
      child: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? const SizedBox.shrink()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final msg = _messages[index];
                      final isLastOutgoing =
                          msg.fromZalo && index == _messages.length - 1;
                      return _buildMessageBubble(
                        msg,
                        showReceipt: isLastOutgoing,
                      );
                    },
                  ),
          ),
          _buildQuickActionBanner(),
        ],
      ),
    );
  }

  Widget _buildQuickActionBanner() {
    final hasAskedPrice = _messages.any((m) => m.fromZalo);
    final hasDeal = _messages.any(
      (m) =>
          m.fromZalo &&
          (m.text.contains('28') || m.text.toLowerCase().contains('chốt')),
    );
    final hasSubmitted = _messages.any(
      (m) =>
          m.fromZalo &&
          (m.text.toLowerCase().contains('duyệt') ||
              m.text.toLowerCase().contains('ok em')),
    );
    final hasQuoteQr = _messages.any((m) => m.kind == 'quote_qr');
    final hasReceipt = _messages.any((m) => m.kind == 'receipt');

    if (!hasAskedPrice) {
      return _actionChip(
        icon: Icons.bolt,
        label: '1. Hỏi giá 3 tấn cá tra 0.8–1kg',
        onTap: () => _sendMessage(
          'Em ơi, nay bên trại còn cá tra thịt loại 8 lạng - 1 ký không? Báo giá giúp anh lấy 3 tấn chiều mai xe qua cân.',
        ),
      );
    }
    if (!hasDeal) {
      return _actionChip(
        icon: Icons.handshake_outlined,
        label: '2. Trả giá 28.300 đ/kg (15h chiều mai bắt)',
        onTap: () => _sendMessage(
          'Chốt 28.300 đ/kg được không em, 15h chiều mai anh cho xe vô cân đủ 3 tấn tại Ao 07!',
        ),
      );
    }
    if (!hasSubmitted) {
      return _actionChip(
        icon: Icons.send_outlined,
        label: '3. Đồng ý gửi Giám đốc duyệt đơn SO0128',
        onTap: () => _sendMessage(
          'Ok em, gửi Giám đốc duyệt giá 28.300 đ/kg giúp anh nhé.',
        ),
      );
    }
    if (hasQuoteQr && !hasReceipt) {
      return _actionChip(
        icon: Icons.receipt_long_outlined,
        label: '4. Gửi ảnh biên lai chuyển khoản cọc 25.470.000 đ',
        onTap: _sendReceiptImage,
      );
    }
    return const SizedBox.shrink();
  }

  Widget _actionChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: ActionChip(
        backgroundColor: Colors.white,
        side: const BorderSide(color: Color(0xffbfdbfe)),
        avatar: Icon(icon, size: 16, color: const Color(0xff0088ff)),
        label: Text(
          label,
          style: const TextStyle(
            color: Color(0xff0088ff),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        onPressed: onTap,
      ),
    );
  }

  Widget _buildMessageBubble(
    ZaloBridgeMessage msg, {
    required bool showReceipt,
  }) {
    if (msg.fromZalo) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12, left: 52),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (msg.kind == 'receipt')
              _buildReceiptBubble(msg)
            else
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xffd5eeff),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xffc2e0f4),
                    width: 0.8,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      msg.text,
                      style: const TextStyle(
                        color: Color(0xff111827),
                        fontSize: 14.5,
                        height: 1.38,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      msg.time,
                      style: const TextStyle(
                        color: Color(0xff6b7280),
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            if (showReceipt) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xffa4b0be),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.done_all, size: 13, color: Colors.white),
                    SizedBox(width: 4),
                    Text(
                      'Đã nhận',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }

    final isLiked = _likedMap[msg.id] ?? false;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14, right: 44),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 15,
            backgroundImage: AssetImage(Images.users[0]),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (msg.kind == 'quote_qr')
                  _buildQuoteQrBubble(msg)
                else
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          msg.text,
                          style: const TextStyle(
                            color: Color(0xff111827),
                            fontSize: 14.5,
                            height: 1.38,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          msg.time,
                          style: const TextStyle(
                            color: Color(0xff6b7280),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                Positioned(
                  right: 4,
                  bottom: -2,
                  child: InkWell(
                    onTap: () => setState(() => _likedMap[msg.id] = !isLiked),
                    borderRadius: BorderRadius.circular(100),
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xffe5e7eb),
                          width: 0.8,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 3,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      child: Icon(
                        isLiked ? Icons.favorite : Icons.favorite_border,
                        size: 13.5,
                        color: isLiked
                            ? const Color(0xffef4444)
                            : const Color(0xff6b7280),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuoteQrBubble(ZaloBridgeMessage msg) {
    final meta = msg.meta ?? {};
    final orderCode = meta['orderCode']?.toString() ?? 'SO0128';
    final deposit = meta['depositAmount']?.toString() ?? '25,470,000 đ';
    final content = meta['content']?.toString() ?? 'COC $orderCode';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xffbfdbfe), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            msg.text,
            style: const TextStyle(
              color: Color(0xff111827),
              fontSize: 13.8,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xfff8fafc),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xffe2e8f0)),
            ),
            child: Column(
              children: [
                const Text(
                  'VIETQR ĐẶT CỌC 30%',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xff0088ff),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xffe2e8f0)),
                  ),
                  child: const Icon(
                    Icons.qr_code_2,
                    size: 110,
                    color: Color(0xff0f172a),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'ACB · 123456789 · $deposit',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xff0f172a),
                  ),
                ),
                Text(
                  'Nội dung: $content',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xff475569),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            msg.time,
            style: const TextStyle(color: Color(0xff6b7280), fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptBubble(ZaloBridgeMessage msg) {
    final meta = msg.meta ?? {};
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xffd5eeff),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xffc2e0f4), width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xffbbf7d0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.check_circle,
                      size: 16,
                      color: Color(0xff16a34a),
                    ),
                    SizedBox(width: 6),
                    Text(
                      'CHUYỂN KHOẢN THÀNH CÔNG',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xff16a34a),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  meta['amount']?.toString() ?? '25,470,000 đ',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xff0f172a),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'NH: ${meta['bankName'] ?? 'ACB'} · STK: ${meta['receiverAccount'] ?? '123456789'}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xff475569),
                  ),
                ),
                Text(
                  'ND: ${meta['content'] ?? 'COC SO0128'} · Mã GD: ${meta['txCode'] ?? 'FT263529918472'}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xff475569),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            msg.text,
            style: const TextStyle(color: Color(0xff111827), fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            msg.time,
            style: const TextStyle(color: Color(0xff6b7280), fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xffe5e7eb), width: 0.8)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              IconButton(
                onPressed: () {},
                icon: const Icon(
                  Icons.sentiment_satisfied_alt_outlined,
                  color: Color(0xff6b7280),
                  size: 25,
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _inputController,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendMessage(),
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xff111827),
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Tin nhắn',
                    hintStyle: TextStyle(
                      color: Color(0xff9ca3af),
                      fontSize: 16,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
              if (_hasTyped)
                IconButton(
                  onPressed: _sendMessage,
                  icon: const Icon(
                    Icons.send,
                    color: Color(0xff0088ff),
                    size: 24,
                  ),
                )
              else ...[
                IconButton(
                  onPressed: () {},
                  icon: const Icon(
                    Icons.more_horiz,
                    color: Color(0xff6b7280),
                    size: 24,
                  ),
                ),
                IconButton(
                  onPressed: () {},
                  icon: const Icon(
                    Icons.mic_none_outlined,
                    color: Color(0xff6b7280),
                    size: 24,
                  ),
                ),
                IconButton(
                  tooltip: 'Gửi ảnh biên lai mẫu',
                  onPressed: _sendReceiptImage,
                  icon: const Icon(
                    Icons.image_outlined,
                    color: Color(0xff6b7280),
                    size: 24,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
