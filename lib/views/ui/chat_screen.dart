import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_core/genui/controller/genui_chat_controller.dart';
import 'package:flutter_core/genui/widgets/genui_chat_drawer.dart';
import 'package:flutter_core/helper/services/odoo_rpc_service.dart';
import 'package:flutter_core/helper/services/zalo_ai_api_service.dart';
import 'package:flutter_core/helper/services/zalo_bridge.dart';
import 'package:flutter_core/helper/theme/app_notifier.dart';
import 'package:flutter_core/helper/theme/theme_customizer.dart';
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
  StreamSubscription<bool>? _thinkingSub;
  bool _isAiThinking = false;
  final Map<String, _AiQuoteDraft> _quoteDrafts = {};
  final Map<String, AiReceiptVerificationResult> _receiptVerifications = {};
  final Set<String> _loadingQuoteIds = {};
  final Set<String> _loadingReceiptIds = {};
  final Set<String> _verifiedReceiptIds = {};
  int? _odooQuotationId;
  String _odooOrderCode = 'SO0128';
  _AiQuoteDraft? _lastApprovedDraft;

  static const _baseConversations = [
    _Conversation(
      initials: 'PAIA',
      title: 'Patsoft AI Assistant',
      preview: 'Đề xuất đội ngũ nhân viên AI...',
      time: '20:21',
    ),
  ];

  void _syncZaloDrafts(List<ZaloBridgeMessage> messages) {
    for (final msg in messages) {
      if (msg.fromZalo &&
          msg.kind == 'text' &&
          !_quoteDrafts.containsKey(msg.id) &&
          !_loadingQuoteIds.contains(msg.id)) {
        _loadingQuoteIds.add(msg.id);
        debugPrint(
          '[ChatScreen] Nhận tin Zalo (${msg.senderName}) -> gọi Gemini extractQuoteForApproval',
        );
        ZaloAiApiService.instance
            .extractQuoteForApproval(
              customerName: msg.senderName,
              message: msg.text,
              history: messages,
            )
            .then((proposal) {
              if (!mounted) return;
              setState(() {
                _loadingQuoteIds.remove(msg.id);
                if (proposal != null) {
                  _quoteDrafts[msg.id] = _AiQuoteDraft.fromProposal(proposal);
                }
              });
            })
            .catchError((_) {
              if (!mounted) return;
              setState(() {
                _loadingQuoteIds.remove(msg.id);
              });
            });
      }

      if (msg.fromZalo &&
          msg.kind == 'receipt' &&
          !_receiptVerifications.containsKey(msg.id) &&
          !_loadingReceiptIds.contains(msg.id)) {
        _loadingReceiptIds.add(msg.id);
        ZaloAiApiService.instance
            .verifyDepositReceipt(
              orderCode: msg.meta?['orderCode']?.toString() ?? _odooOrderCode,
              receiptMeta: msg.meta ?? const {},
            )
            .then((result) {
              _loadingReceiptIds.remove(msg.id);
              if (!mounted) return;
              setState(() {
                _receiptVerifications[msg.id] = result;
              });
            });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _zaloMessages = ZaloBridge.instance.loadMessages();
    _isAiThinking = ZaloBridge.instance.isAiThinking();
    _syncZaloDrafts(_zaloMessages);
    if (_zaloMessages.isNotEmpty) {
      _selectedConversation = 0;
    }

    _thinkingSub = ZaloBridge.instance.aiThinkingStream.listen((thinking) {
      if (!mounted) return;
      setState(() => _isAiThinking = thinking);
      if (thinking) _scrollZaloToBottom();
    });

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
          for (final d in _quoteDrafts.values) {
            d.dispose();
          }
          _quoteDrafts.clear();
          _receiptVerifications.clear();
          _loadingQuoteIds.clear();
          _loadingReceiptIds.clear();
          _verifiedReceiptIds.clear();
          _odooQuotationId = null;
          _odooOrderCode = 'SO0128';
          _lastApprovedDraft = null;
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
    _thinkingSub?.cancel();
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
        .firstWhere((m) => m.fromZalo, orElse: () => latest)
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

  _OdooOrderStage get _currentOrderStage {
    final hasConfirmed = _zaloMessages.any((m) => m.kind == 'confirmed');
    if (hasConfirmed) return _OdooOrderStage.sale;

    final hasReceipt = _zaloMessages.any((m) => m.kind == 'receipt');
    if (hasReceipt) return _OdooOrderStage.verifying;

    final hasBooked =
        _zaloMessages.any((m) => m.kind == 'quote_qr') ||
        _quoteDrafts.values.any((d) => d.approved);
    if (hasBooked) return _OdooOrderStage.booked;

    if (_quoteDrafts.isNotEmpty) return _OdooOrderStage.toBook;

    return _OdooOrderStage.draft;
  }

  String _nowTime() {
    final now = TimeOfDay.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  void _sendZaloReply() {
    final text = _zaloReplyController.text.trim();
    if (text.isEmpty) return;

    final customerName = _conversations.first.title;
    ZaloBridge.instance.sendMessage(
      ZaloBridgeMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        senderName: customerName,
        text: text,
        time: _nowTime(),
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
    final stage = _currentOrderStage;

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
                  backgroundColor: const Color(
                    0xff0088ff,
                  ).withValues(alpha: 0.14),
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
                            'Zalo OA · Odoo 19 (SO0128)',
                            muted: true,
                            fontSize: 11,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                _buildOrderStageBadge(stage),
                MySpacing.width(4),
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
              itemCount:
                  _zaloMessages.length +
                  ((_isAiThinking || _loadingQuoteIds.isNotEmpty) ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _zaloMessages.length) {
                  return _buildAiThinkingBubble();
                }
                final msg = _zaloMessages[index];
                if (!msg.fromZalo) {
                  final isDark =
                      ThemeCustomizer.instance.theme == ThemeMode.dark;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12, left: 48),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: MySpacing.xy(14, 10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xff2d333d)
                              : const Color(0xfff1f3f5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: contentTheme.cardBorder,
                            width: 0.8,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.25 : 0.08,
                              ),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            MyText.bodySmall(
                              msg.text,
                              color: contentTheme.onBackground,
                              fontSize: 13.5,
                            ),
                            MySpacing.height(4),
                            MyText.labelSmall(
                              msg.time,
                              color: contentTheme.cardTextMuted,
                              fontSize: 10.5,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                final draft = _quoteDrafts[msg.id];
                final isReceipt = msg.kind == 'receipt';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14, right: 24),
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
                        _buildDirectorApprovalCard(
                          customerName: msg.senderName,
                          draft: draft,
                        ),
                      ],
                      if (isReceipt) ...[
                        MySpacing.height(10),
                        _buildReceiptVerificationCard(
                          customerName: msg.senderName,
                          msg: msg,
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
                    hintText: 'Nhắn trực tiếp sang Zalo của $customerName...',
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

  Widget _buildAiThinkingBubble() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: Alignment.centerRight,
        child: MyContainer.bordered(
          padding: MySpacing.xy(14, 10),
          borderRadiusAll: 12,
          color: contentTheme.cardBackground,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: contentTheme.primary,
                ),
              ),
              MySpacing.width(8),
              MyText.bodySmall(
                _loadingQuoteIds.isNotEmpty && !_isAiThinking
                    ? 'PAIA đang phân tích yêu cầu báo giá...'
                    : 'PAIA đang suy nghĩ trả lời...',
                muted: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrderStageBadge(_OdooOrderStage stage) {
    final (label, color) = switch (stage) {
      _OdooOrderStage.draft => ('draft · Tư vấn', contentTheme.secondary),
      _OdooOrderStage.toBook => (
        'to_book · Chờ sếp duyệt',
        contentTheme.warning,
      ),
      _OdooOrderStage.booked => ('booked · Chờ cọc 30%', contentTheme.info),
      _OdooOrderStage.verifying => (
        'Vision · Đối soát cọc',
        contentTheme.primary,
      ),
      _OdooOrderStage.sale => ('sale · Đã chốt đơn', contentTheme.success),
    };

    return MyContainer(
      padding: MySpacing.xy(10, 5),
      borderRadiusAll: 100,
      color: color.withValues(alpha: 0.14),
      child: MyText.labelSmall(label, color: color, fontWeight: 700),
    );
  }

  Widget _buildDirectorApprovalCard({
    required String customerName,
    required _AiQuoteDraft draft,
  }) {
    final total = draft.computedTotal;
    final deposit = (total * 0.3).round();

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
                  RemixIcons.shield_check_line,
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
                      'Trình Giám đốc duyệt giá · SO0128',
                      fontWeight: 700,
                    ),
                    MyText.labelSmall(
                      'Giá niêm yết: ${_formatVnd(draft.listedPrice)} đ  •  Giá sàn nội bộ: ${_formatVnd(draft.floorPrice)} đ',
                      muted: true,
                    ),
                  ],
                ),
              ),
              MyContainer(
                padding: MySpacing.xy(10, 4),
                borderRadiusAll: 100,
                color:
                    (draft.approved
                            ? contentTheme.success
                            : draft.rejected
                            ? contentTheme.danger
                            : contentTheme.warning)
                        .withValues(alpha: 0.16),
                child: MyText.labelSmall(
                  draft.approved
                      ? 'booked · Đã duyệt'
                      : draft.rejected
                      ? 'book_refused'
                      : 'to_book · Chờ duyệt',
                  color: draft.approved
                      ? contentTheme.success
                      : draft.rejected
                      ? contentTheme.danger
                      : contentTheme.warning,
                  fontWeight: 700,
                ),
              ),
            ],
          ),
          MySpacing.height(12),
          AppInput(
            controller: draft.productController,
            label: 'Mặt hàng (${draft.pondNote})',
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
                  label: 'Đơn giá (đ)',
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
                child: _buildSummaryBox(
                  'Tổng đơn dự kiến',
                  '${_formatVnd(total)} đ',
                  contentTheme.onBackground,
                  contentTheme.background,
                ),
              ),
              MySpacing.width(10),
              Expanded(
                child: _buildSummaryBox(
                  'Yêu cầu cọc (30%)',
                  '${_formatVnd(deposit)} đ',
                  contentTheme.primary,
                  contentTheme.primary.withValues(alpha: 0.1),
                ),
              ),
            ],
          ),
          MySpacing.height(12),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!draft.approved)
                  OutlinedButton(
                    onPressed: draft.rejected
                        ? null
                        : () => _rejectQuote(customerName, draft),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: contentTheme.danger,
                      side: BorderSide(
                        color: contentTheme.danger.withValues(alpha: 0.4),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Từ chối'),
                  ),
                ElevatedButton.icon(
                  onPressed: draft.approved
                      ? null
                      : () => _approveAndSendQuote(customerName, draft),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: contentTheme.primary,
                    foregroundColor: contentTheme.onPrimary,
                    disabledBackgroundColor: contentTheme.success.withValues(
                      alpha: 0.2,
                    ),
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
                    draft.approved
                        ? 'Đã duyệt & gửi VietQR'
                        : 'Duyệt & Gửi Báo Giá + VietQR',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptVerificationCard({
    required String customerName,
    required ZaloBridgeMessage msg,
  }) {
    final isVerified =
        _verifiedReceiptIds.contains(msg.id) ||
        _zaloMessages.any((m) => m.kind == 'confirmed');
    final verification = _receiptVerifications[msg.id];
    if (verification == null) {
      return MyContainer.bordered(
        padding: MySpacing.all(14),
        borderRadiusAll: 12,
        color: contentTheme.cardBackground,
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: contentTheme.info,
              ),
            ),
            MySpacing.width(10),
            MyText.bodySmall('Đang gọi AI Vision đối soát biên lai...'),
          ],
        ),
      );
    }

    return MyContainer.bordered(
      padding: MySpacing.all(14),
      borderRadiusAll: 12,
      color: contentTheme.cardBackground,
      borderColor: isVerified
          ? contentTheme.success.withValues(alpha: 0.5)
          : contentTheme.info.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MyContainer.rounded(
                paddingAll: 6,
                color: contentTheme.info.withValues(alpha: 0.14),
                child: Icon(
                  RemixIcons.scan_2_line,
                  size: 16,
                  color: contentTheme.info,
                ),
              ),
              MySpacing.width(8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MyText.bodySmall(
                      'Gemini Vision · Đối soát biên lai cọc',
                      fontWeight: 700,
                    ),
                    MyText.labelSmall(
                      'Độ tin cậy OCR: ${verification.confidencePercent}%  •  Mã GD: ${verification.txCode}',
                      muted: true,
                    ),
                  ],
                ),
              ),
              MyContainer(
                padding: MySpacing.xy(10, 4),
                borderRadiusAll: 100,
                color: (isVerified ? contentTheme.success : contentTheme.info)
                    .withValues(alpha: 0.16),
                child: MyText.labelSmall(
                  isVerified ? 'Đã chốt sale' : verification.status,
                  color: isVerified ? contentTheme.success : contentTheme.info,
                  fontWeight: 700,
                ),
              ),
            ],
          ),
          MySpacing.height(10),
          ...verification.checks.map(
            (check) => _buildCheckRow(check.label, check.detail),
          ),
          MySpacing.height(12),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: isVerified
                  ? null
                  : () => _confirmDepositAndCompleteOrder(customerName, msg),
              style: ElevatedButton.styleFrom(
                backgroundColor: contentTheme.success,
                foregroundColor: contentTheme.onSuccess,
                disabledBackgroundColor: contentTheme.success.withValues(
                  alpha: 0.2,
                ),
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
                isVerified
                    ? RemixIcons.check_double_line
                    : RemixIcons.verified_badge_line,
                size: 16,
              ),
              label: Text(
                isVerified
                    ? 'Đã xác nhận cọc & Chốt đơn SO0128'
                    : 'Xác nhận cọc & Chốt đơn (sale)',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(
            RemixIcons.checkbox_circle_fill,
            size: 14,
            color: contentTheme.success,
          ),
          MySpacing.width(6),
          Expanded(child: MyText.labelSmall('$label: $value')),
        ],
      ),
    );
  }

  Widget _buildSummaryBox(
    String label,
    String value,
    Color textColor,
    Color bgColor,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MyText.labelMedium(label, fontWeight: 600),
        MySpacing.height(6),
        MyContainer(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          borderRadiusAll: 12,
          color: bgColor,
          child: MyText.bodySmall(value, color: textColor, fontWeight: 700),
        ),
      ],
    );
  }

  Future<void> _rejectQuote(String customerName, _AiQuoteDraft draft) async {
    setState(() => draft.rejected = true);
    final replyText = await ZaloAiApiService.instance.buildRejectedQuoteMessage(
      customerName: customerName,
      orderCode: _odooOrderCode,
      suggestedPrice: draft.listedPrice,
    );
    if (!mounted) return;
    ZaloBridge.instance.sendMessage(
      ZaloBridgeMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        senderName: customerName,
        text: replyText,
        time: _nowTime(),
        fromZalo: false,
      ),
    );
  }

  Future<void> _approveAndSendQuote(
    String customerName,
    _AiQuoteDraft draft,
  ) async {
    final total = draft.computedTotal;
    final deposit = (total * 0.3).round();
    final qty = draft.parsedQuantity;
    final price = draft.parsedUnitPrice;
    final product = draft.productController.text.trim();

    setState(() {
      draft.approved = true;
      draft.rejected = false;
      _lastApprovedDraft = draft;
    });

    // Gọi hàm tạo báo giá trên Odoo
    String orderCode = _odooOrderCode;
    try {
      debugPrint(
        '[ChatScreen] Bấm Duyệt -> gọi Odoo createQuotation (product=$product, qty=$qty, price=$price)',
      );
      final quotation = await OdooRpcService.instance.createQuotation(
        productName: product,
        quantity: qty.toDouble(),
        unitPrice: price.toDouble(),
      );
      _odooQuotationId = quotation.id;
      _odooOrderCode = quotation.name;
      orderCode = quotation.name;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã tạo báo giá $orderCode trên Odoo!'),
            backgroundColor: contentTheme.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Không tạo được báo giá trên Odoo: ${e.toString().replaceFirst('Exception: ', '')}',
            ),
            backgroundColor: contentTheme.warning,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }

    final replyText = await ZaloAiApiService.instance.buildApprovedQuoteMessage(
      customerName: customerName,
      orderCode: orderCode,
      product: product,
      quantity: qty,
      unitPrice: price,
      total: total,
      deposit: deposit,
    );
    if (!mounted) return;

    ZaloBridge.instance.sendMessage(
      ZaloBridgeMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        senderName: customerName,
        text: replyText,
        time: _nowTime(),
        fromZalo: false,
        kind: 'quote_qr',
        meta: {
          'orderCode': orderCode,
          'depositAmount': '${_formatVnd(deposit)} đ',
          'content': 'COC $orderCode',
        },
      ),
    );
  }

  Future<void> _confirmDepositAndCompleteOrder(
    String customerName,
    ZaloBridgeMessage receiptMsg,
  ) async {
    final txCode = receiptMsg.meta?['txCode']?.toString() ?? 'FT263529918472';
    final amount = receiptMsg.meta?['amount']?.toString() ?? '1,425,000 đ';

    setState(() => _verifiedReceiptIds.add(receiptMsg.id));

    // Khi xác nhận đã chuyển khoản thành công -> Tạo Khách hàng & Tạo SO trên Odoo
    String orderCode = _odooOrderCode;
    final draft = _lastApprovedDraft;
    final product =
        draft?.productController.text.trim() ?? 'Sản phẩm theo đơn hàng';
    final quantity = draft?.parsedQuantity ?? 500;
    try {
      debugPrint(
        '[ChatScreen] Xác nhận cọc -> gọi Odoo createCustomer("$customerName") + createSaleOrder',
      );
      final partnerId = await OdooRpcService.instance.createCustomer(
        name: customerName,
      );
      final so = await OdooRpcService.instance.createSaleOrder(
        partnerId: partnerId,
        productName: product,
        quantity: quantity.toDouble(),
        unitPrice: (draft?.parsedUnitPrice ?? 9500).toDouble(),
        existingQuotationId: _odooQuotationId,
      );
      orderCode = so.name;
      _odooOrderCode = so.name;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã tạo khách hàng "$customerName" & chốt đơn $orderCode trên Odoo!',
            ),
            backgroundColor: contentTheme.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Không chốt được SO trên Odoo: ${e.toString().replaceFirst('Exception: ', '')}',
            ),
            backgroundColor: contentTheme.warning,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }

    final replyText = await ZaloAiApiService.instance
        .buildConfirmedOrderMessage(
          customerName: customerName,
          orderCode: orderCode,
          product: product,
          quantity: quantity,
          amount: amount,
          txCode: txCode,
        );
    if (!mounted) return;

    ZaloBridge.instance.sendMessage(
      ZaloBridgeMessage(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        senderName: customerName,
        text: replyText,
        time: _nowTime(),
        fromZalo: false,
        kind: 'confirmed',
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
              // IconButton(
              //   tooltip: 'Tạo hội thoại mới',
              //   visualDensity: VisualDensity.compact,
              //   onPressed: () {
              //     setState(() {
              //       _selectedConversation = _zaloMessages.isNotEmpty ? 1 : 0;
              //       _mobileShowChat = true;
              //     });
              //     if (Get.isRegistered<GenUiChatController>()) {
              //       Get.find<GenUiChatController>().clearChat();
              //     }
              //   },
              //   icon: Icon(
              //     RemixIcons.edit_box_line,
              //     color: contentTheme.secondary,
              //     size: 18,
              //   ),
              // ),
            ],
          ),
          MySpacing.height(8),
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
            'Tin nhắn',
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
                            color: const Color(
                              0xff0088ff,
                            ).withValues(alpha: 0.14),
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

enum _OdooOrderStage { draft, toBook, booked, verifying, sale }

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
  final String pondNote;
  final int listedPrice;
  final int floorPrice;
  bool approved = false;
  bool rejected = false;

  _AiQuoteDraft({
    required String product,
    required int quantity,
    required int unitPrice,
    required this.pondNote,
    required this.listedPrice,
    required this.floorPrice,
  }) : productController = TextEditingController(text: product),
       quantityController = TextEditingController(text: quantity.toString()),
       unitPriceController = TextEditingController(text: unitPrice.toString());

  factory _AiQuoteDraft.fromProposal(AiQuoteProposal proposal) {
    return _AiQuoteDraft(
      product: proposal.product,
      quantity: proposal.quantity,
      unitPrice: proposal.dealPrice,
      pondNote: proposal.pondNote,
      listedPrice: proposal.listedPrice,
      floorPrice: proposal.floorPrice,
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
  }
}
