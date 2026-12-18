import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_core/genui/controller/genui_chat_controller.dart';
import 'package:flutter_core/genui/widgets/genui_chat_drawer.dart';
import 'package:flutter_core/helper/services/zalo_bridge.dart';
import 'package:flutter_core/helper/theme/app_notifier.dart';
import 'package:flutter_core/helper/utils/ui_mixins.dart';
import 'package:flutter_core/helper/widgets/my_container.dart';
import 'package:flutter_core/helper/widgets/my_spacing.dart';
import 'package:flutter_core/helper/widgets/my_text.dart';
import 'package:flutter_core/views/layout/layout.dart';
import 'package:flutter_core/widgets/app_input.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:remixicon/remixicon.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with UIMixin {
  int _selectedConversation = 0;
  bool _mobileShowChat = true;
  String _query = '';

  final TextEditingController _zaloReplyController = TextEditingController();
  final ScrollController _zaloScrollController = ScrollController();

  List<ZaloBridgeMessage> _zaloMessages = [];
  StreamSubscription<List<ZaloBridgeMessage>>? _zaloSub;
  final Map<String, _AiQuoteDraft> _quoteDrafts = {};

  static const _baseConversations = [
    _Conversation(
      initials: 'NI',
      title: 'NIVO',
      preview: 'Đề xuất đội ngũ nhân viên AI...',
      time: '20:21',
    ),
    _Conversation(
      initials: 'CT',
      title: 'Cá trại',
      preview: 'Chào mừng anh Triết...',
      time: '20:21',
    ),
  ];

  void _syncZaloDrafts(List<ZaloBridgeMessage> messages) {
    for (final msg in messages) {
      if (msg.fromZalo &&
          msg.text.toLowerCase().contains('báo giá') &&
          !_quoteDrafts.containsKey(msg.id)) {
        _quoteDrafts[msg.id] = _AiQuoteDraft.fromCustomerMessage(msg.text);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _zaloMessages = ZaloBridge.instance.loadMessages();
    _syncZaloDrafts(_zaloMessages);
    if (_zaloMessages.isNotEmpty) {
      _selectedConversation = 0;
    }

    _zaloSub = ZaloBridge.instance.messagesStream.listen((messages) {
      if (!mounted) return;
      final hadZalo = _zaloMessages.isNotEmpty;
      final prevLen = _zaloMessages.length;
      setState(() {
        _zaloMessages = messages;
        _syncZaloDrafts(messages);
        if (!hadZalo && messages.isNotEmpty) {
          _selectedConversation = 0;
        } else if (messages.length > prevLen && messages.last.fromZalo) {
          _selectedConversation = 0;
        } else if (messages.isEmpty) {
          _quoteDrafts.clear();
          if (_selectedConversation >= _conversations.length) {
            _selectedConversation = 0;
          }
        }
      });
      _scrollZaloToBottom();
    });
  }

  void _scrollZaloToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_zaloScrollController.hasClients) {
        _zaloScrollController.animateTo(
          _zaloScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _zaloSub?.cancel();
    _zaloReplyController.dispose();
    _zaloScrollController.dispose();
    for (final draft in _quoteDrafts.values) {
      draft.dispose();
    }
    super.dispose();
  }

  List<_Conversation> get _conversations {
    if (_zaloMessages.isEmpty) return _baseConversations;

    final latest = _zaloMessages.last;
    final senderName = _zaloMessages
        .firstWhere(
          (m) => m.fromZalo,
          orElse: () => latest,
        )
        .senderName;
    final parts = senderName.trim().split(RegExp(r'\s+'));
    final initials = parts.length >= 2
        ? '${parts.first[0]}${parts.last[0]}'.toUpperCase()
        : senderName.substring(0, senderName.length >= 2 ? 2 : 1).toUpperCase();

    return [
      _Conversation(
        initials: initials,
        title: senderName,
        preview: latest.text,
        time: latest.time,
        isZalo: true,
      ),
      ..._baseConversations,
    ];
  }

  bool get _isZaloSelected =>
      _zaloMessages.isNotEmpty && _selectedConversation == 0;

  void _sendZaloReply() {
    final text = _zaloReplyController.text.trim();
    if (text.isEmpty) return;

    final now = TimeOfDay.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final customerName = _conversations.first.title;
    ZaloBridge.instance.sendMessage(
      ZaloBridgeMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        senderName: customerName,
        text: text,
        time: timeStr,
        fromZalo: false,
      ),
    );
    _zaloReplyController.clear();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AppNotifier>();
    return Layout(
      scrollContent: false,
      showGenUiLauncher: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 720) {
            if (_mobileShowChat) {
              return _buildChatPanel(
                onBack: () => setState(() => _mobileShowChat = false),
              );
            }
            return _buildConversationList();
          }

          return Row(
            children: [
              SizedBox(width: 248, child: _buildConversationList()),
              VerticalDivider(width: 1, color: contentTheme.cardBorder),
              Expanded(child: _buildChatPanel()),
            ],
          );
        },
      ),
    );
  }

  Widget _buildChatPanel({VoidCallback? onBack}) {
    if (_isZaloSelected) {
      return _buildZaloChatPanel(onBack: onBack);
    }

    final safeIndex = _selectedConversation.clamp(0, _conversations.length - 1);
    return GenUiChatDrawer(
      embedded: true,
      title: '${_conversations[safeIndex].title} · Agent',
      onBack: onBack,
    );
  }

  Widget _buildZaloChatPanel({VoidCallback? onBack}) {
    final customerName = _conversations.first.title;
    final initials = _conversations.first.initials;

    return Container(
      color: contentTheme.background,
      child: Column(
        children: [
          Container(
            padding: MySpacing.xy(14, 12),
            color: contentTheme.cardBackground,
            child: Row(
              children: [
                if (onBack != null) ...[
                  IconButton(
                    tooltip: 'Quay lại danh sách',
                    visualDensity: VisualDensity.compact,
                    onPressed: onBack,
                    icon: Icon(
                      RemixIcons.arrow_left_line,
                      size: 20,
                      color: contentTheme.onBackground,
                    ),
                  ),
                  MySpacing.width(4),
                ],
                CircleAvatar(
                  radius: 18,
                  backgroundColor: const Color(0xff0088ff).withValues(alpha: 0.14),
                  child: MyText.labelSmall(
                    initials,
                    color: const Color(0xff0088ff),
                    fontWeight: 700,
                  ),
                ),
                MySpacing.width(10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MyText.titleSmall(customerName, fontWeight: 700),
                      MySpacing.height(2),
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: contentTheme.success,
                              shape: BoxShape.circle,
                            ),
                          ),
                          MySpacing.width(5),
                          MyText.labelSmall(
                            'Zalo · Real-time',
                            muted: true,
                            fontSize: 11,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Xóa hội thoại Zalo',
                  onPressed: ZaloBridge.instance.clearMessages,
                  icon: Icon(
                    RemixIcons.delete_bin_line,
                    size: 18,
                    color: contentTheme.cardTextMuted,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: contentTheme.cardBorder),
          Expanded(
            child: ListView.builder(
              controller: _zaloScrollController,
              padding: MySpacing.all(16),
              itemCount: _zaloMessages.length,
              itemBuilder: (context, index) {
                final msg = _zaloMessages[index];
                if (!msg.fromZalo) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12, left: 48),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: MyContainer(
                        padding: MySpacing.xy(14, 10),
                        borderRadiusAll: 12,
                        color: contentTheme.primary,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            MyText.bodySmall(
                              msg.text,
                              color: contentTheme.onPrimary,
                              fontSize: 13.5,
                            ),
                            MySpacing.height(4),
                            MyText.labelSmall(
                              msg.time,
                              color: contentTheme.onPrimary.withValues(alpha: 0.78),
                              fontSize: 10.5,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                final draft = _quoteDrafts[msg.id];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14, right: 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MyContainer.bordered(
                        padding: MySpacing.xy(14, 10),
                        borderRadiusAll: 12,
                        color: contentTheme.cardBackground,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            MyText.labelSmall(
                              '${msg.senderName} · Zalo',
                              color: const Color(0xff0088ff),
                              fontWeight: 600,
                            ),
                            MySpacing.height(3),
                            MyText.bodySmall(msg.text, fontSize: 13.5),
                            MySpacing.height(4),
                            MyText.labelSmall(
                              msg.time,
                              muted: true,
                              fontSize: 10.5,
                            ),
                          ],
                        ),
                      ),
                      if (draft != null) ...[
                        MySpacing.height(10),
                        _buildAiQuoteApprovalCard(
                          customerName: msg.senderName,
                          draft: draft,
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
          Divider(height: 1, color: contentTheme.cardBorder),
          Container(
            padding: MySpacing.all(10),
            color: contentTheme.cardBackground,
            child: Row(
              children: [
                Expanded(
                  child: AppInput(
                    controller: _zaloReplyController,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendZaloReply(),
                    hintText: 'Trả lời tin nhắn Zalo của $customerName...',
                    fontSize: 13,
                  ),
                ),
                MySpacing.width(8),
                Material(
                  color: contentTheme.primary,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _sendZaloReply,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Icon(
                        RemixIcons.send_plane_2_fill,
                        size: 18,
                        color: contentTheme.onPrimary,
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

  Widget _buildAiQuoteApprovalCard({
    required String customerName,
    required _AiQuoteDraft draft,
  }) {
    final total = draft.computedTotal;

    return MyContainer.bordered(
      padding: MySpacing.all(14),
      borderRadiusAll: 12,
      color: contentTheme.cardBackground,
      borderColor: draft.approved
          ? contentTheme.success.withValues(alpha: 0.5)
          : contentTheme.primary.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MyContainer.rounded(
                paddingAll: 6,
                color: contentTheme.primary.withValues(alpha: 0.14),
                child: Icon(
                  RemixIcons.sparkling_2_line,
                  size: 16,
                  color: contentTheme.primary,
                ),
              ),
              MySpacing.width(8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MyText.bodySmall(
                      'PAIA AI · Đề xuất Form Báo Giá',
                      fontWeight: 700,
                    ),
                    MyText.labelSmall(
                      'Tự động trích xuất từ tin nhắn Zalo của $customerName',
                      muted: true,
                    ),
                  ],
                ),
              ),
              MyContainer(
                padding: MySpacing.xy(10, 4),
                borderRadiusAll: 100,
                color: (draft.approved
                        ? contentTheme.success
                        : contentTheme.warning)
                    .withValues(alpha: 0.16),
                child: MyText.labelSmall(
                  draft.approved ? 'Đã duyệt & gửi' : 'Chờ duyệt',
                  color: draft.approved
                      ? contentTheme.success
                      : contentTheme.warning,
                  fontWeight: 700,
                ),
              ),
            ],
          ),
          MySpacing.height(12),
          AppInput(
            controller: draft.productController,
            label: 'Sản phẩm đề xuất',
            fontSize: 12.5,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
          ),
          MySpacing.height(10),
          Row(
            children: [
              Expanded(
                child: AppInput(
                  controller: draft.quantityController,
                  label: 'Số lượng',
                  keyboardType: TextInputType.number,
                  fontSize: 12.5,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              MySpacing.width(10),
              Expanded(
                child: AppInput(
                  controller: draft.unitPriceController,
                  label: 'Đơn giá (₫)',
                  keyboardType: TextInputType.number,
                  fontSize: 12.5,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          MySpacing.height(10),
          Row(
            children: [
              Expanded(
                child: AppInput(
                  controller: draft.leadTimeController,
                  label: 'Thời gian sản xuất',
                  fontSize: 12.5,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
              ),
              MySpacing.width(10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MyText.labelMedium('Tổng cộng tạm tính', fontWeight: 600),
                    MySpacing.height(6),
                    MyContainer(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      borderRadiusAll: 12,
                      color: contentTheme.primary.withValues(alpha: 0.1),
                      child: MyText.bodySmall(
                        '${_formatVnd(total)} ₫',
                        color: contentTheme.primary,
                        fontWeight: 700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          MySpacing.height(12),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: draft.approved
                  ? null
                  : () => _approveAndSendQuote(customerName, draft),
              style: ElevatedButton.styleFrom(
                backgroundColor: contentTheme.primary,
                foregroundColor: contentTheme.onPrimary,
                disabledBackgroundColor:
                    contentTheme.success.withValues(alpha: 0.2),
                disabledForegroundColor: contentTheme.success,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: Icon(
                draft.approved
                    ? RemixIcons.check_double_line
                    : RemixIcons.check_line,
                size: 16,
              ),
              label: Text(
                draft.approved ? 'Đã duyệt & gửi sang Zalo' : 'Duyệt & Gửi báo giá',
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _approveAndSendQuote(String customerName, _AiQuoteDraft draft) {
    final total = draft.computedTotal;
    final qty = draft.parsedQuantity;
    final price = draft.parsedUnitPrice;
    final product = draft.productController.text.trim();
    final leadTime = draft.leadTimeController.text.trim();

    final replyText = 'Chào $customerName, PAIA gửi bạn báo giá chi tiết:\n'
        '• Sản phẩm: $product\n'
        '• Số lượng: ${_formatVnd(qty)} cái\n'
        '• Đơn giá: ${_formatVnd(price)} ₫/cái\n'
        '• Tổng cộng: ${_formatVnd(total)} ₫\n'
        '• Thời gian hoàn thành: $leadTime\n'
        'Bạn xác nhận giúp mình để tiến hành sản xuất nhé!';

    final now = TimeOfDay.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    setState(() => draft.approved = true);
    ZaloBridge.instance.sendMessage(
      ZaloBridgeMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        senderName: customerName,
        text: replyText,
        time: timeStr,
        fromZalo: false,
      ),
    );
  }

  String _formatVnd(int value) {
    final str = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < str.length; i++) {
      final revIndex = str.length - i;
      buffer.write(str[i]);
      if (revIndex > 1 && revIndex % 3 == 1) {
        buffer.write(',');
      }
    }
    return buffer.toString();
  }

  Widget _buildConversationList({bool compact = false}) {
    return Container(
      color: contentTheme.cardBackground,
      padding: MySpacing.xy(compact ? 12 : 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: MyText.titleMedium('Office', fontWeight: 600)),
              IconButton(
                tooltip: 'Tạo hội thoại mới',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  setState(() {
                    _selectedConversation = _zaloMessages.isNotEmpty ? 1 : 0;
                    _mobileShowChat = true;
                  });
                  if (Get.isRegistered<GenUiChatController>()) {
                    Get.find<GenUiChatController>().clearChat();
                  }
                },
                icon: Icon(
                  RemixIcons.edit_box_line,
                  color: contentTheme.secondary,
                  size: 18,
                ),
              ),
            ],
          ),
          AppInput(
            hintText: 'Tìm phòng',
            fontSize: 12.5,
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
            prefixIcon: Icon(
              RemixIcons.search_line,
              size: 16,
              color: contentTheme.cardTextMuted,
            ),
            prefixIconConstraints: const BoxConstraints(minWidth: 36),
          ),
          MySpacing.height(16),
          MyText.labelSmall(
            'NHÓM',
            color: contentTheme.cardTextMuted,
            fontWeight: 600,
          ),
          MySpacing.height(8),
          if (compact)
            Expanded(
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _visibleConversationIndices.length,
                separatorBuilder: (_, _) => MySpacing.width(8),
                itemBuilder: (context, index) => SizedBox(
                  width: 210,
                  child: _buildConversationTile(
                    _visibleConversationIndices[index],
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: ListView(
                children: _visibleConversationIndices
                    .map(_buildConversationTile)
                    .toList(),
              ),
            ),
        ],
      ),
    );
  }

  List<int> get _visibleConversationIndices {
    final list = _conversations;
    return List.generate(list.length, (index) => index).where((index) {
      final conversation = list[index];
      return conversation.title.toLowerCase().contains(_query) ||
          conversation.preview.toLowerCase().contains(_query);
    }).toList();
  }

  Widget _buildConversationTile(int index) {
    final conversation = _conversations[index];
    final isSelected = _selectedConversation == index;

    return Material(
      color: isSelected
          ? contentTheme.primary.withValues(alpha: 0.1)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() {
          _selectedConversation = index;
          _mobileShowChat = true;
        }),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: conversation.isZalo
                    ? const Color(0xff0088ff).withValues(alpha: 0.14)
                    : contentTheme.primary.withValues(alpha: 0.14),
                child: MyText.labelSmall(
                  conversation.initials,
                  color: conversation.isZalo
                      ? const Color(0xff0088ff)
                      : contentTheme.primary,
                  fontWeight: 600,
                ),
              ),
              MySpacing.width(10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: MyText.bodySmall(
                            conversation.title,
                            fontWeight: 600,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (conversation.isZalo) ...[
                          MySpacing.width(4),
                          MyContainer(
                            padding: MySpacing.xy(5, 1),
                            borderRadiusAll: 4,
                            color: const Color(0xff0088ff).withValues(alpha: 0.14),
                            child: MyText.labelSmall(
                              'Zalo',
                              fontSize: 9.5,
                              fontWeight: 700,
                              color: const Color(0xff0088ff),
                            ),
                          ),
                        ],
                      ],
                    ),
                    MyText.labelSmall(
                      conversation.preview,
                      color: contentTheme.cardTextMuted,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              MySpacing.width(6),
              MyText.labelSmall(
                conversation.time,
                color: contentTheme.cardTextMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Conversation {
  final String initials;
  final String title;
  final String preview;
  final String time;
  final bool isZalo;

  const _Conversation({
    required this.initials,
    required this.title,
    required this.preview,
    required this.time,
    this.isZalo = false,
  });
}

class _AiQuoteDraft {
  final TextEditingController productController;
  final TextEditingController quantityController;
  final TextEditingController unitPriceController;
  final TextEditingController leadTimeController;
  bool approved = false;

  _AiQuoteDraft({
    required String product,
    required int quantity,
    required int unitPrice,
    required String leadTime,
  })  : productController = TextEditingController(text: product),
        quantityController = TextEditingController(text: quantity.toString()),
        unitPriceController = TextEditingController(text: unitPrice.toString()),
        leadTimeController = TextEditingController(text: leadTime);

  factory _AiQuoteDraft.fromCustomerMessage(String message) {
    final lower = message.toLowerCase();
    final qtyMatch = RegExp(r'(\d[\d.,]*)').firstMatch(message);
    final rawQty = qtyMatch?.group(1)?.replaceAll(RegExp(r'[.,]'), '');
    final qty = int.tryParse(rawQty ?? '') ?? 1000;

    final isGiftBag = lower.contains('gói quà');
    final isBreadBag =
        lower.contains('bánh mì') || lower.contains('thực phẩm');
    final product = isGiftBag
        ? 'Bao bì giấy gói quà cao cấp (Couche/Kraft 220gsm, in logo)'
        : isBreadBag
            ? 'Bao bì giấy Kraft đựng bánh mì (in 2 màu, an toàn thực phẩm)'
            : 'Sản phẩm bao bì giấy theo yêu cầu';
    final unitPrice = isGiftBag ? 2400 : (qty >= 1000 ? 1250 : 1500);

    return _AiQuoteDraft(
      product: product,
      quantity: qty,
      unitPrice: unitPrice,
      leadTime: '3 - 5 ngày làm việc',
    );
  }

  int get parsedQuantity =>
      int.tryParse(quantityController.text.replaceAll(RegExp(r'[^0-9]'), '')) ??
      0;

  int get parsedUnitPrice =>
      int.tryParse(
        unitPriceController.text.replaceAll(RegExp(r'[^0-9]'), ''),
      ) ??
      0;

  int get computedTotal => parsedQuantity * parsedUnitPrice;

  void dispose() {
    productController.dispose();
    quantityController.dispose();
    unitPriceController.dispose();
    leadTimeController.dispose();
  }
}
