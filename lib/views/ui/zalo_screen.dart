import 'dart:async';

import 'package:flutter/material.dart';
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
  final String _senderName = 'Nguyễn Tín';

  List<_ZaloMessage> _messages = [];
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
    final likedMap = {for (final m in _messages) m.id: m.liked};
    setState(() {
      _messages = items
          .map(
            (e) => _ZaloMessage(
              id: e.id,
              text: e.text,
              time: e.time,
              isMe: e.fromZalo,
              liked: likedMap[e.id] ?? false,
            ),
          )
          .toList();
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

  void _sendMessage([String? presetText]) {
    final text = (presetText ?? _inputController.text).trim();
    if (text.isEmpty) return;

    final now = TimeOfDay.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    ZaloBridge.instance.sendMessage(
      ZaloBridgeMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        senderName: _senderName,
        text: text,
        time: timeStr,
        fromZalo: true,
      ),
    );
    if (presetText == null) {
      _inputController.clear();
    }

    // Nếu chưa phải yêu cầu báo giá -> AI tự trả lời tư vấn và đồng bộ cả 2 bên (/zalo & /chat)
    if (!text.toLowerCase().contains('báo giá')) {
      Future.delayed(const Duration(milliseconds: 600), () {
        if (!mounted) return;
        final replyNow = TimeOfDay.now();
        final replyTime =
            '${replyNow.hour.toString().padLeft(2, '0')}:${replyNow.minute.toString().padLeft(2, '0')}';
        ZaloBridge.instance.sendMessage(
          ZaloBridgeMessage(
            id: '${DateTime.now().microsecondsSinceEpoch}_ai',
            senderName: _senderName,
            text:
                'Chào anh Tín! Bên em hiện có các mẫu bao bì giấy Kraft và giấy Couche cao cấp chuyên dùng gói quà (định lượng 180–250gsm, có quai xách hoặc nắp gập, in logo theo yêu cầu). Anh dự kiến đặt khoảng bao nhiêu cái để em lên phương án phù hợp nhất ạ?',
            time: replyTime,
            fromZalo: false,
          ),
        );
      });
    }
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
                    : 'Chuyển sang Patsoft OA',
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
                                    'Patsoft - Nhà cung cấp giải pháp E...',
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
                  Icons.format_list_bulleted,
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
    final hasAskedQuote = _messages.any(
      (m) => m.isMe && m.text.toLowerCase().contains('báo giá'),
    );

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
                          msg.isMe && index == _messages.length - 1;
                      return _buildMessageBubble(
                        msg,
                        showReceipt: isLastOutgoing,
                      );
                    },
                  ),
          ),
          if (_messages.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: ActionChip(
                backgroundColor: Colors.white,
                side: const BorderSide(color: Color(0xffbfdbfe)),
                avatar: const Icon(
                  Icons.bolt,
                  size: 16,
                  color: Color(0xff0088ff),
                ),
                label: const Text(
                  'Chào! anh muốn đặt bao bì giấy gói quà, tư vấn cho anh nhé.',
                  style: TextStyle(
                    color: Color(0xff0088ff),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                onPressed: () => _sendMessage(
                  'Chào! anh muốn đặt bao bì giấy gói quà, tư vấn cho anh nhé.',
                ),
              ),
            )
          else if (!hasAskedQuote)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: ActionChip(
                backgroundColor: Colors.white,
                side: const BorderSide(color: Color(0xffbfdbfe)),
                avatar: const Icon(
                  Icons.request_quote_outlined,
                  size: 16,
                  color: Color(0xff0088ff),
                ),
                label: const Text(
                  'Gửi báo giá cho anh 1000 bao bì giấy gói quà nhé',
                  style: TextStyle(
                    color: Color(0xff0088ff),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                onPressed: () => _sendMessage(
                  'Gửi báo giá cho anh 1000 bao bì giấy gói quà nhé',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(
    _ZaloMessage msg, {
    required bool showReceipt,
  }) {
    if (msg.isMe) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12, left: 56),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                      fontSize: 15.5,
                      height: 1.35,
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

    return Padding(
      padding: const EdgeInsets.only(bottom: 14, right: 48),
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
                          fontSize: 15.5,
                          height: 1.35,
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
                    onTap: () => setState(() => msg.liked = !msg.liked),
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
                        msg.liked ? Icons.favorite : Icons.favorite_border,
                        size: 13.5,
                        color: msg.liked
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

  Widget _buildInputBar() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Color(0xffe5e7eb), width: 0.8),
        ),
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
                  onPressed: () {},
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

class _ZaloMessage {
  final String id;
  final String text;
  final String time;
  final bool isMe;
  bool liked;

  _ZaloMessage({
    required this.id,
    required this.text,
    required this.time,
    required this.isMe,
    this.liked = false,
  });
}
