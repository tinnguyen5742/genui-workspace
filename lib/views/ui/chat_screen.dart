import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_core/genui/widgets/genui_chat_drawer.dart';
import 'package:flutter_core/helper/services/odoo_rpc_service.dart';
import 'package:flutter_core/helper/services/zalo_ai_api_service.dart';
import 'package:flutter_core/helper/services/zalo_bridge.dart';
import 'package:flutter_core/helper/services/zalo_oa_service.dart';
import 'package:flutter_core/helper/theme/app_notifier.dart';
import 'package:flutter_core/helper/theme/theme_customizer.dart';
import 'package:flutter_core/helper/utils/ui_mixins.dart';
import 'package:flutter_core/helper/widgets/my_container.dart';
import 'package:flutter_core/helper/widgets/my_spacing.dart';
import 'package:flutter_core/helper/widgets/my_text.dart';
import 'package:flutter_core/views/layout/layout.dart';
import 'package:flutter_core/widgets/app_input.dart';
import 'package:provider/provider.dart';
import 'package:remixicon/remixicon.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen>
    with UIMixin, WidgetsBindingObserver {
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

  // Global guard tránh 2 instance ChatScreen hoặc polling trùng lặp trả lời 2 lần cho cùng 1 tin nhắn
  static final Set<String> _globalAutoRepliedOaMsgIds = {};
  static final Set<String> _globalInFlightOaThreads = {};
  static final Set<String> _globalCheckedQuoteMsgIds = {};

  // Real Zalo OA state (song song với ZaloBridge mockup)
  List<ZaloOaThread> _realOaThreads = [];
  final Map<String, List<ZaloBridgeMessage>> _realOaMessages = {};
  final Map<String, String> _lastThreadFingerprints = {};
  final Set<String> _initializedOaThreadIds = {};
  final Set<String> _seenOaMsgIds = {};
  bool _isLoadingOaThreads = false;
  bool _isLoadingOaMessages = false;
  bool _isDraftingAiSuggestion = false;
  bool _isAutoReplyingOa = false;
  bool _autoAiReplyOa = true;
  bool _isPollingOa = false;
  bool _isAppVisible = true;
  int _oaPollIntervalSec = 5;
  int _oaIdlePolls = 0;
  String? _oaError;
  Timer? _oaPollTimer;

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
                  _quoteDrafts.removeWhere(
                    (_, d) => !d.approved && !d.rejected,
                  );
                  _quoteDrafts[msg.id] = _AiQuoteDraft.fromProposal(proposal);
                }
              });
              _scrollZaloToBottom();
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
    WidgetsBinding.instance.addObserver(this);
    _zaloMessages = ZaloBridge.instance.loadMessages();
    _isAiThinking = ZaloBridge.instance.isAiThinking();
    _syncZaloDrafts(_zaloMessages);
    if (_zaloMessages.isNotEmpty) {
      _selectedConversation = 0;
    }

    _initRealZaloOa();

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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible =
        state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
    if (_isAppVisible == visible) return;
    _isAppVisible = visible;
    if (!visible) {
      _oaPollTimer?.cancel();
      _oaPollTimer = null;
    } else if (_realOaThreads.isNotEmpty) {
      _resetOaPollingBackoff();
      _loadRealZaloThreads(silent: true);
    }
  }

  Future<void> _initRealZaloOa() async {
    final config = await ZaloOaConfig.load();
    if (!mounted || config.accessToken.isEmpty) return;

    _resetOaPollingBackoff();
    await _loadRealZaloThreads();
  }

  void _resetOaPollingBackoff() {
    _oaIdlePolls = 0;
    _oaPollIntervalSec = 5;
    _scheduleNextOaPoll();
  }

  void _scheduleNextOaPoll() {
    _oaPollTimer?.cancel();
    if (!mounted || !_isAppVisible) return;
    _oaPollTimer = Timer(Duration(seconds: _oaPollIntervalSec), () async {
      if (!mounted || !_isAppVisible) return;
      if (_isPollingOa) {
        _scheduleNextOaPoll();
        return;
      }
      _isPollingOa = true;
      try {
        await _loadRealZaloThreads(silent: true);
      } finally {
        _isPollingOa = false;
        _scheduleNextOaPoll();
      }
    });
  }

  Future<void> _loadRealZaloThreads({bool silent = false}) async {
    if (!silent) {
      _resetOaPollingBackoff();
      setState(() {
        _isLoadingOaThreads = true;
        _oaError = null;
      });
    }
    try {
      final threads = await ZaloOaService.instance.fetchRecentThreads(
        count: 10,
      );
      if (!mounted) return;

      var anyThreadChanged = false;
      final changedUserIds = <String>{};
      for (final t in threads) {
        final fp = '${t.lastTimeText}|${t.lastMessage}';
        if (_lastThreadFingerprints[t.userId] != fp) {
          anyThreadChanged = true;
          changedUserIds.add(t.userId);
          _lastThreadFingerprints[t.userId] = fp;
        }
      }

      setState(() {
        _realOaThreads = threads;
        _isLoadingOaThreads = false;
        _oaError = null;
      });

      final selected = _selectedConversationItem;
      final targetThread =
          selected.realOaThread ??
          (_realOaThreads.isNotEmpty && _zaloMessages.isEmpty
              ? _realOaThreads.first
              : null);

      if (targetThread != null) {
        final notLoadedYet = !_realOaMessages.containsKey(targetThread.userId);
        if (!silent ||
            notLoadedYet ||
            changedUserIds.contains(targetThread.userId)) {
          await _loadRealOaMessages(targetThread, silent: true);
        }
      }

      if (silent) {
        if (anyThreadChanged) {
          _oaIdlePolls = 0;
          _oaPollIntervalSec = 5;
        } else {
          _oaIdlePolls++;
          if (_oaIdlePolls >= 10) {
            _oaPollIntervalSec = 30;
          } else if (_oaIdlePolls >= 6) {
            _oaPollIntervalSec = 15;
          } else if (_oaIdlePolls >= 3) {
            _oaPollIntervalSec = 10;
          }
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingOaThreads = false;
        if (!silent) {
          _oaError = e.toString().replaceFirst('Exception: ', '');
        }
      });
    }
  }

  Future<void> _loadRealOaMessages(
    ZaloOaThread thread, {
    bool silent = false,
  }) async {
    if (!silent) setState(() => _isLoadingOaMessages = true);
    try {
      final isFirstInit = !_initializedOaThreadIds.contains(thread.userId);
      final fetchCount = (!silent || isFirstInit) ? 30 : 10;
      final fetched = await ZaloOaService.instance.fetchThreadMessages(
        thread.userId,
        thread.displayName,
        count: fetchCount,
      );
      if (!mounted) return;

      // Khi polling (10 tin mới nhất), gộp với lịch sử cũ hơn đã tải trước đó để không bị mất tin cũ
      final prevMsgs = _realOaMessages[thread.userId] ?? const [];
      final List<ZaloBridgeMessage> msgs;
      if (fetchCount == 10 && prevMsgs.length > 10) {
        final fetchedIds = fetched.map((m) => m.id).toSet();
        final older = prevMsgs
            .where((m) => !fetchedIds.contains(m.id))
            .toList();
        msgs = [...older, ...fetched];
      } else {
        msgs = fetched;
      }

      final hasChanged =
          prevMsgs.length != msgs.length ||
          (msgs.isNotEmpty &&
              (prevMsgs.isEmpty || prevMsgs.last.id != msgs.last.id));

      setState(() {
        _realOaMessages[thread.userId] = msgs;
        _isLoadingOaMessages = false;
      });

      if (isFirstInit) {
        _initializedOaThreadIds.add(thread.userId);
        for (final m in msgs) {
          _seenOaMsgIds.add(m.id);
        }
        if (msgs.isNotEmpty) {
          final lastMsg = msgs.last;
          final ageMs = lastMsg.timestampMs > 0
              ? DateTime.now().millisecondsSinceEpoch - lastMsg.timestampMs
              : 999999999;
          if (lastMsg.fromZalo && ageMs <= 5 * 60 * 1000) {
            await _handleIncomingRealOaMessage(thread, lastMsg, msgs);
          }
        }
      } else if (msgs.isNotEmpty) {
        final newIncoming = msgs
            .where((m) => m.fromZalo && !_seenOaMsgIds.contains(m.id))
            .toList();
        for (final m in msgs) {
          _seenOaMsgIds.add(m.id);
        }
        // Chỉ tự động trả lời nếu tin cuối cùng thật sự là tin khách mới gửi (chưa có OA trả lời sau đó)
        if (newIncoming.isNotEmpty && msgs.last.fromZalo) {
          _scrollZaloToBottom();
          await _handleIncomingRealOaMessage(thread, msgs.last, msgs);
        }
      }

      final isCurrentThread =
          _selectedConversationItem.realOaThread?.userId == thread.userId;
      if (isCurrentThread && (!silent || hasChanged)) {
        _scrollZaloToBottom();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingOaMessages = false);
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Không tải được tin nhắn Zalo OA: ${e.toString().replaceFirst('Exception: ', '')}',
            ),
            backgroundColor: contentTheme.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  /// Lọc nhanh các câu hỏi về phần mềm / ERP / kỹ thuật của khách hàng thật Patsoft
  /// để AI không tự động xen vào trả lời.
  bool _isSoftwareOrErpInquiry(String text) {
    final lower = text.toLowerCase();
    const blockedKeywords = [
      'erp',
      'phần mềm',
      'phan mem',
      'odoo',
      'triển khai',
      'trien khai',
      'chuyển đổi số',
      'chuyen doi so',
      'crm',
      'hrm',
      'wms',
      'mes',
      'source code',
      'mã nguồn',
      'tích hợp api',
      'webhook',
      'server',
      'hosting',
      'website',
      'ứng dụng',
      'mobile app',
      'tuyển dụng',
      'tuyen dung',
      'bảo trì hệ thống',
      'lỗi hệ thống',
      'demo hệ thống',
      'giải pháp phần mềm',
      'tư vấn erp',
      'báo giá erp',
    ];
    return blockedKeywords.any(lower.contains);
  }

  Future<void> _handleIncomingRealOaMessage(
    ZaloOaThread thread,
    ZaloBridgeMessage msg,
    List<ZaloBridgeMessage> history,
  ) async {
    final trimmed = msg.text.trim();
    if (trimmed.isEmpty || (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
      return;
    }
    // Bỏ qua nếu khách hỏi về ERP / phần mềm / chủ đề công ty thật (để nhân viên/OA tự trả lời).
    if (_isSoftwareOrErpInquiry(trimmed)) {
      debugPrint(
        '[ChatScreen] Bỏ qua AI auto-reply cho "${thread.displayName}" (khớp từ khóa ERP/phần mềm).',
      );
      return;
    }
    if (_globalAutoRepliedOaMsgIds.contains(msg.id) ||
        _globalInFlightOaThreads.contains(thread.userId)) {
      return;
    }
    _globalAutoRepliedOaMsgIds.add(msg.id);

    // 1. Tự động đọc Odoo + gọi Gemini trả lời khách hàng qua Zalo OA
    if (_autoAiReplyOa) {
      _globalInFlightOaThreads.add(thread.userId);
      setState(() => _isAutoReplyingOa = true);
      _scrollZaloToBottom();
      try {
        debugPrint(
          '[ChatScreen] Tin Zalo OA mới từ ${thread.displayName} (id=${msg.id}) -> đọc Odoo & gọi Gemini trả lời',
        );
        final result = await ZaloAiApiService.instance.processCustomerMessage(
          customerName: thread.displayName,
          message: trimmed,
          history: history,
        );
        if (result.replyText.contains('[SKIP_REPLY]')) {
          debugPrint(
            '[ChatScreen] Gemini trả về [SKIP_REPLY] -> không tự gửi tin sang Zalo OA.',
          );
          if (!mounted) return;
          setState(() => _isAutoReplyingOa = false);
          return;
        }
        await ZaloOaService.instance.sendTextMessage(
          userId: thread.userId,
          text: result.replyText,
        );
        if (!mounted) return;
        setState(() {
          final current =
              List<ZaloBridgeMessage>.from(
                _realOaMessages[thread.userId] ?? const [],
              )..add(
                ZaloBridgeMessage(
                  id: DateTime.now().microsecondsSinceEpoch.toString(),
                  senderName: thread.displayName,
                  text: result.replyText,
                  time: _nowTime(),
                  fromZalo: false,
                  timestampMs: DateTime.now().millisecondsSinceEpoch,
                ),
              );
          _realOaMessages[thread.userId] = current;
          _isAutoReplyingOa = false;
        });
        _scrollZaloToBottom();
      } catch (e) {
        if (!mounted) return;
        setState(() => _isAutoReplyingOa = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'AI tự động trả lời Zalo OA lỗi: ${e.toString().replaceFirst('Exception: ', '')}',
            ),
            backgroundColor: contentTheme.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } finally {
        _globalInFlightOaThreads.remove(thread.userId);
      }
    }

    // 2. Kiểm tra xem khách có đủ thông tin số lượng + sản phẩm để lập form trình duyệt giá không
    // Bỏ qua nếu tin nhắn chỉ hỏi tình trạng giao hàng / đơn hàng hoặc xác nhận chuyển khoản
    if (!_isDeliveryOrStatusInquiry(trimmed) &&
        !_isDepositConfirmationMessage(msg) &&
        !_globalCheckedQuoteMsgIds.contains(msg.id) &&
        !_quoteDrafts.containsKey(msg.id)) {
      _globalCheckedQuoteMsgIds.add(msg.id);
      _loadingQuoteIds.add(msg.id);
      try {
        final proposal = await ZaloAiApiService.instance
            .extractQuoteForApproval(
              customerName: thread.displayName,
              message: trimmed,
              history: history,
            );
        if (!mounted) return;
        setState(() {
          _loadingQuoteIds.remove(msg.id);
          if (proposal != null) {
            _quoteDrafts.removeWhere((_, d) => !d.approved && !d.rejected);
            _quoteDrafts[msg.id] = _AiQuoteDraft.fromProposal(proposal);
          }
        });
        if (proposal != null) _scrollZaloToBottom();
      } catch (_) {
        if (!mounted) return;
        setState(() => _loadingQuoteIds.remove(msg.id));
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _oaPollTimer?.cancel();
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
    final list = <_Conversation>[];

    for (final thread in _realOaThreads) {
      list.add(
        _Conversation(
          initials: thread.initials,
          title: thread.displayName,
          preview: thread.lastMessage,
          time: thread.lastTimeText,
          badgeLabel: 'Zalo OA',
          realOaThread: thread,
        ),
      );
    }

    if (_zaloMessages.isNotEmpty) {
      final latest = _zaloMessages.last;
      final senderName = _zaloMessages
          .firstWhere((m) => m.fromZalo, orElse: () => latest)
          .senderName;
      final parts = senderName.trim().split(RegExp(r'\s+'));
      final initials = parts.length >= 2
          ? '${parts.first[0]}${parts.last[0]}'.toUpperCase()
          : senderName
                .substring(0, senderName.length >= 2 ? 2 : 1)
                .toUpperCase();

      list.add(
        _Conversation(
          initials: initials,
          title: senderName,
          preview: latest.text,
          time: latest.time,
          badgeLabel: 'Zalo',
          isMockZalo: true,
        ),
      );
    }

    list.addAll(_baseConversations);
    return list;
  }

  _Conversation get _selectedConversationItem {
    final list = _conversations;
    final safeIndex = _selectedConversation.clamp(0, list.length - 1);
    return list[safeIndex];
  }

  List<ZaloBridgeMessage> get _activeZaloMessages {
    final selected = _selectedConversationItem;
    if (selected.realOaThread != null) {
      return _realOaMessages[selected.realOaThread!.userId] ?? const [];
    }
    return _zaloMessages;
  }

  bool _isConfirmedMessage(ZaloBridgeMessage m, {String? orderCode}) {
    final isMatch =
        m.kind == 'confirmed' ||
        (!m.fromZalo &&
            (m.text.contains('ĐÃ CHỐT ĐƠN (sale)') ||
                m.text.contains('xác nhận đặt cọc thành công')));
    if (!isMatch) return false;
    if (orderCode != null && orderCode.isNotEmpty && orderCode != 'SO0128') {
      final codeRegex = RegExp(r'\b(S\d{3,}|SO\d{3,})\b', caseSensitive: false);
      final foundCodes = codeRegex
          .allMatches(m.text)
          .map((e) => e.group(1)!.toUpperCase())
          .toSet();
      if (foundCodes.isNotEmpty &&
          !foundCodes.contains(orderCode.toUpperCase())) {
        return false;
      }
    }
    return true;
  }

  bool _isApprovedQuoteMessage(ZaloBridgeMessage m) =>
      m.kind == 'quote_qr' ||
      (!m.fromZalo &&
          (m.text.contains('Giám đốc đã duyệt báo giá') ||
              m.text.contains('COC ')));

  _OdooOrderStage get _currentOrderStage {
    final msgs = _activeZaloMessages;
    final lastQuoteIdx = msgs.lastIndexWhere(_isApprovedQuoteMessage);
    final lastConfirmedIdx = msgs.lastIndexWhere(_isConfirmedMessage);
    final lastDepositIdx = msgs.lastIndexWhere(_isDepositConfirmationMessage);

    if (lastConfirmedIdx >= 0 && lastConfirmedIdx > lastQuoteIdx) {
      return _OdooOrderStage.sale;
    }

    if (lastDepositIdx >= 0 && lastDepositIdx > lastQuoteIdx) {
      return _OdooOrderStage.verifying;
    }

    if (lastQuoteIdx >= 0 || _quoteDrafts.values.any((d) => d.approved)) {
      return _OdooOrderStage.booked;
    }

    if (_quoteDrafts.isNotEmpty) return _OdooOrderStage.toBook;

    return _OdooOrderStage.draft;
  }

  String _nowTime() {
    final now = TimeOfDay.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _sendZaloReply() async {
    final text = _zaloReplyController.text.trim();
    if (text.isEmpty) return;

    final selected = _selectedConversationItem;
    final realThread = selected.realOaThread;

    if (realThread != null) {
      _zaloReplyController.clear();
      try {
        await ZaloOaService.instance.sendTextMessage(
          userId: realThread.userId,
          text: text,
        );
        if (!mounted) return;
        setState(() {
          final current =
              List<ZaloBridgeMessage>.from(
                _realOaMessages[realThread.userId] ?? const [],
              )..add(
                ZaloBridgeMessage(
                  id: DateTime.now().microsecondsSinceEpoch.toString(),
                  senderName: realThread.displayName,
                  text: text,
                  time: _nowTime(),
                  fromZalo: false,
                ),
              );
          _realOaMessages[realThread.userId] = current;
        });
        _scrollZaloToBottom();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gửi tin Zalo OA thất bại: ${e.toString().replaceFirst('Exception: ', '')}',
            ),
            backgroundColor: contentTheme.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    final customerName = selected.title;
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

  Future<void> _draftAiSuggestionForRealOa(ZaloOaThread thread) async {
    final history = _realOaMessages[thread.userId] ?? const [];
    if (history.isEmpty) return;

    setState(() => _isDraftingAiSuggestion = true);
    try {
      final lastMsg = history.lastWhere(
        (m) => m.fromZalo,
        orElse: () => history.last,
      );
      final result = await ZaloAiApiService.instance.processCustomerMessage(
        customerName: thread.displayName,
        message: lastMsg.text,
        history: history,
      );
      if (!mounted) return;
      _zaloReplyController.text = result.replyText;
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: contentTheme.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isDraftingAiSuggestion = false);
    }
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
    final selected = _selectedConversationItem;
    if (selected.realOaThread != null || selected.isMockZalo) {
      return _buildZaloChatPanel(
        onBack: onBack,
        realThread: selected.realOaThread,
      );
    }

    return GenUiChatDrawer(
      embedded: true,
      title: '${selected.title} · Agent',
      onBack: onBack,
    );
  }

  Widget _buildZaloChatPanel({VoidCallback? onBack, ZaloOaThread? realThread}) {
    final selected = _selectedConversationItem;
    final customerName = realThread?.displayName ?? selected.title;
    final initials = realThread?.initials ?? selected.initials;
    final messages = _activeZaloMessages;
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
                  backgroundImage:
                      (realThread != null && realThread.avatarUrl.isNotEmpty)
                      ? NetworkImage(realThread.avatarUrl)
                      : null,
                  child: (realThread != null && realThread.avatarUrl.isNotEmpty)
                      ? null
                      : MyText.labelSmall(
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
                            realThread != null
                                ? 'Zalo OA · Odoo (${_resolveActiveOrderInfo().orderCode})'
                                : 'Zalo Mockup · Odoo (${_resolveActiveOrderInfo().orderCode})',
                            muted: true,
                            fontSize: 11,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (realThread != null) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(100),
                    onTap: () =>
                        setState(() => _autoAiReplyOa = !_autoAiReplyOa),
                    child: MyContainer(
                      padding: MySpacing.xy(10, 5),
                      borderRadiusAll: 100,
                      color:
                          (_autoAiReplyOa
                                  ? contentTheme.success
                                  : contentTheme.secondary)
                              .withValues(alpha: 0.14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _autoAiReplyOa
                                ? RemixIcons.robot_2_fill
                                : RemixIcons.pause_circle_line,
                            size: 13,
                            color: _autoAiReplyOa
                                ? contentTheme.success
                                : contentTheme.secondary,
                          ),
                          MySpacing.width(4),
                          MyText.labelSmall(
                            _autoAiReplyOa ? 'AI tự động' : 'AI tạm tắt',
                            color: _autoAiReplyOa
                                ? contentTheme.success
                                : contentTheme.secondary,
                            fontWeight: 700,
                          ),
                        ],
                      ),
                    ),
                  ),
                  MySpacing.width(6),
                ],
                _buildOrderStageBadge(stage),
                MySpacing.width(4),
                if (realThread != null)
                  IconButton(
                    tooltip: 'Tải lại tin nhắn Zalo OA',
                    onPressed: _isLoadingOaMessages
                        ? null
                        : () => _loadRealOaMessages(realThread),
                    icon: Icon(
                      RemixIcons.refresh_line,
                      size: 18,
                      color: contentTheme.cardTextMuted,
                    ),
                  )
                else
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
            child: _isLoadingOaMessages && messages.isEmpty
                ? Center(
                    child: CircularProgressIndicator(
                      color: contentTheme.primary,
                    ),
                  )
                : ListView.builder(
                    controller: _zaloScrollController,
                    padding: MySpacing.all(16),
                    itemCount:
                        messages.length +
                        ((_isAiThinking ||
                                _isAutoReplyingOa ||
                                _loadingQuoteIds.isNotEmpty)
                            ? 1
                            : 0),
                    itemBuilder: (context, index) {
                      if (index == messages.length) {
                        return _buildAiThinkingBubble();
                      }
                      final msg = messages[index];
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
                      final isReceipt = _isDepositConfirmationMessage(msg);
                      if (isReceipt &&
                          msg.kind != 'receipt' &&
                          !_receiptVerifications.containsKey(msg.id)) {
                        _receiptVerifications[msg.id] =
                            _buildManualDepositVerification(
                              customerName: msg.senderName,
                              msg: msg,
                            );
                      }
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
                if (realThread != null) ...[
                  OutlinedButton.icon(
                    onPressed: _isDraftingAiSuggestion
                        ? null
                        : () => _draftAiSuggestionForRealOa(realThread),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: contentTheme.primary,
                      side: BorderSide(
                        color: contentTheme.primary.withValues(alpha: 0.4),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: _isDraftingAiSuggestion
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: contentTheme.primary,
                            ),
                          )
                        : const Icon(RemixIcons.sparkling_2_line, size: 16),
                    label: Text(
                      _isDraftingAiSuggestion ? 'AI...' : 'AI gợi ý',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  MySpacing.width(8),
                ],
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
                _isAutoReplyingOa
                    ? 'PAIA đang đọc Odoo & trả lời Zalo OA...'
                    : (_loadingQuoteIds.isNotEmpty && !_isAiThinking)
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
                      'Trình Giám đốc duyệt giá · ${_resolveActiveOrderInfo().orderCode}',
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
                if (draft.approved &&
                    _currentOrderStage != _OdooOrderStage.sale)
                  ElevatedButton.icon(
                    onPressed: () => _confirmDepositAndCompleteOrder(
                      customerName,
                      ZaloBridgeMessage(
                        id: 'manual_${_odooOrderCode}_${DateTime.now().millisecondsSinceEpoch}',
                        senderName: customerName,
                        text: 'Admin/Sếp xác nhận đã nhận tiền cọc',
                        time: _nowTime(),
                        fromZalo: true,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: contentTheme.success,
                      foregroundColor: contentTheme.onSuccess,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(RemixIcons.verified_badge_line, size: 16),
                    label: const Text('Xác nhận đã nhận cọc & Chốt đơn'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _isDeliveryOrStatusInquiry(String text) {
    final lower = text.toLowerCase();
    const keywords = [
      'giao hàng',
      'tình trạng',
      'trạng thái',
      'tiến độ',
      'lộ trình',
      'bao giờ giao',
      'khi nào giao',
      'vận chuyển',
      'xuất kho',
      'ship',
    ];
    return keywords.any(lower.contains);
  }

  bool _isDepositConfirmationMessage(ZaloBridgeMessage msg) {
    if (msg.kind == 'receipt') return true;
    if (!msg.fromZalo) return false;
    final lower = msg.text.toLowerCase();
    const keywords = [
      'đã chuyển',
      'chuyển cọc',
      'chuyển khoản',
      'đã ck',
      'ck rồi',
      'thanh toán rồi',
      'đã thanh toán',
      'gửi tiền rồi',
      'check xem có chưa',
      'kiểm tra giúp',
    ];
    if (keywords.any(lower.contains)) return true;
    if (msg.text.trim() == '[image]' &&
        (_lastApprovedDraft != null ||
            _activeZaloMessages.any((m) => m.text.contains('COC ')))) {
      return true;
    }
    return false;
  }

  ({
    String orderCode,
    String depositText,
    String product,
    int quantity,
    int unitPrice,
  })
  _resolveActiveOrderInfo() {
    var orderCode = _odooOrderCode;
    var depositText = '';
    var product = _lastApprovedDraft?.productController.text.trim() ?? '';
    var quantity = _lastApprovedDraft?.parsedQuantity ?? 0;
    var unitPrice = _lastApprovedDraft?.parsedUnitPrice ?? 0;

    if (_lastApprovedDraft != null) {
      final dep = (_lastApprovedDraft!.computedTotal * 0.3).round();
      if (dep > 0) depositText = '${_formatVnd(dep)} đ';
    }

    for (final m in _activeZaloMessages.reversed) {
      final text = m.text;
      if (orderCode == 'SO0128' || orderCode.isEmpty) {
        final cocMatch = RegExp(
          r'COC\s+(S\d+|SO\d+)',
          caseSensitive: false,
        ).firstMatch(text);
        final donMatch = RegExp(
          r'đơn hàng\s+(S\d+|SO\d+)',
          caseSensitive: false,
        ).firstMatch(text);
        final found = cocMatch?.group(1) ?? donMatch?.group(1);
        if (found != null && found.isNotEmpty) {
          orderCode = found.toUpperCase();
        }
      }
      if (depositText.isEmpty) {
        final depMatch = RegExp(
          r'Đặt cọc[^:]*:\s*([\d.,]+\s*đ)',
          caseSensitive: false,
        ).firstMatch(text);
        if (depMatch != null) {
          depositText = depMatch.group(1)!.trim();
        }
      }
      if (product.isEmpty) {
        final prodMatch = RegExp(
          r'Sản phẩm:\s*(.+)',
          caseSensitive: false,
        ).firstMatch(text);
        if (prodMatch != null) {
          product = prodMatch.group(1)!.trim();
        }
      }
      if (quantity <= 0) {
        final qtyMatch = RegExp(
          r'Số lượng:\s*([\d.,]+)',
          caseSensitive: false,
        ).firstMatch(text);
        if (qtyMatch != null) {
          quantity =
              int.tryParse(
                qtyMatch.group(1)!.replaceAll(RegExp(r'[.,]'), ''),
              ) ??
              0;
        }
      }
      if (unitPrice <= 0) {
        final priceMatch = RegExp(
          r'Đơn giá[^:]*:\s*([\d.,]+)',
          caseSensitive: false,
        ).firstMatch(text);
        if (priceMatch != null) {
          unitPrice =
              int.tryParse(
                priceMatch.group(1)!.replaceAll(RegExp(r'[.,]'), ''),
              ) ??
              0;
        }
      }
    }

    return (
      orderCode: orderCode,
      depositText: depositText.isNotEmpty ? depositText : 'Theo đơn $orderCode',
      product: product.isNotEmpty ? product : 'Sản phẩm theo đơn hàng',
      quantity: quantity > 0 ? quantity : 1,
      unitPrice: unitPrice > 0 ? unitPrice : 9500,
    );
  }

  AiReceiptVerificationResult _buildManualDepositVerification({
    required String customerName,
    required ZaloBridgeMessage msg,
  }) {
    final info = _resolveActiveOrderInfo();
    final hasImage = msg.text.trim() == '[image]';

    return AiReceiptVerificationResult(
      status: 'Chờ kiểm tra TK & Duyệt',
      confidencePercent: 100,
      txCode: hasImage ? 'Ảnh CK từ Zalo' : 'Chưa kèm ảnh biên lai',
      receiverAccount: 'Tài khoản công ty',
      amountText: info.depositText,
      transferContent: 'COC ${info.orderCode}',
      checks: [
        AiReceiptCheckItem(
          label: 'Khách hàng',
          detail: '$customerName báo đã chuyển khoản cọc',
          passed: true,
        ),
        AiReceiptCheckItem(
          label: 'Số tiền cọc cần đối soát (30%)',
          detail: info.depositText,
          passed: true,
        ),
        AiReceiptCheckItem(
          label: 'Nội dung chuyển khoản',
          detail: 'COC ${info.orderCode}',
          passed: true,
        ),
        AiReceiptCheckItem(
          label: 'Hướng dẫn duyệt',
          detail: hasImage
              ? 'Kiểm tra ảnh khách gửi trên Zalo rồi bấm Duyệt chốt sale'
              : 'Khách chưa gửi ảnh — Kiểm tra biến động số dư ngân hàng / hỏi Sếp rồi bấm Duyệt chốt sale',
          passed: true,
        ),
      ],
    );
  }

  Widget _buildReceiptVerificationCard({
    required String customerName,
    required ZaloBridgeMessage msg,
  }) {
    final info = _resolveActiveOrderInfo();
    final msgIndex = _activeZaloMessages.indexWhere((m) => m.id == msg.id);
    final hasConfirmedAfterMsg = msgIndex >= 0
        ? _activeZaloMessages
              .skip(msgIndex + 1)
              .any((m) => _isConfirmedMessage(m, orderCode: info.orderCode))
        : false;
    final isVerified =
        _verifiedReceiptIds.contains(msg.id) || hasConfirmedAfterMsg;
    final verification = _receiptVerifications[msg.id];
    final isManualCheck = msg.kind != 'receipt';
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

    final accentColor = isVerified
        ? contentTheme.success
        : (isManualCheck ? contentTheme.warning : contentTheme.info);

    return MyContainer.bordered(
      padding: MySpacing.all(14),
      borderRadiusAll: 12,
      color: contentTheme.cardBackground,
      borderColor: accentColor.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MyContainer.rounded(
                paddingAll: 6,
                color: accentColor.withValues(alpha: 0.14),
                child: Icon(
                  isManualCheck
                      ? RemixIcons.bank_card_line
                      : RemixIcons.scan_2_line,
                  size: 16,
                  color: accentColor,
                ),
              ),
              MySpacing.width(8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MyText.bodySmall(
                      isManualCheck
                          ? 'Nhắc kiểm tra chuyển khoản · ${info.orderCode}'
                          : 'Gemini Vision · Đối soát biên lai cọc',
                      fontWeight: 700,
                    ),
                    MyText.labelSmall(
                      isManualCheck
                          ? 'Khách chưa gửi ảnh biên lai • Kiểm tra ngân hàng trước khi duyệt'
                          : 'Độ tin cậy OCR: ${verification.confidencePercent}%  •  Mã GD: ${verification.txCode}',
                      muted: true,
                    ),
                  ],
                ),
              ),
              MyContainer(
                padding: MySpacing.xy(10, 4),
                borderRadiusAll: 100,
                color: accentColor.withValues(alpha: 0.16),
                child: MyText.labelSmall(
                  isVerified ? 'Đã chốt sale' : verification.status,
                  color: accentColor,
                  fontWeight: 700,
                ),
              ),
            ],
          ),
          MySpacing.height(10),
          ...verification.checks.map(
            (check) => _buildCheckRow(
              check.label,
              check.detail,
              isWarning: isManualCheck && !isVerified,
            ),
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
                    ? 'Đã duyệt chốt sale ${info.orderCode}'
                    : 'Duyệt chốt sale (${info.orderCode})',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckRow(String label, String value, {bool isWarning = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              isWarning
                  ? RemixIcons.information_line
                  : RemixIcons.checkbox_circle_fill,
              size: 14,
              color: isWarning ? contentTheme.warning : contentTheme.success,
            ),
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

  Future<String> _resolveCustomerPhone(ZaloOaThread? realThread) async {
    for (final msg in _activeZaloMessages.reversed) {
      if (!msg.fromZalo) continue;
      final normalized = msg.text.replaceAll(RegExp(r'[\s.\-]'), '');
      final match = RegExp(r'(?:\+84|0)\d{9,10}').firstMatch(normalized);
      if (match != null) {
        return match.group(0)!;
      }
    }
    if (realThread != null) {
      try {
        final detail = await ZaloOaService.instance.getUserDetail(
          realThread.userId,
        );
        final shared = detail['shared_info'];
        if (shared is Map) {
          final rawPhone = shared['phone']?.toString().trim() ?? '';
          if (rawPhone.isNotEmpty) return rawPhone;
        }
      } catch (_) {
        // Bỏ qua nếu Zalo OA chưa có thông tin shared_info.phone
      }
    }
    return '';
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

    // Gọi hàm tạo khách hàng + báo giá trên Odoo
    String orderCode = _odooOrderCode;
    final realThread = _selectedConversationItem.realOaThread;
    try {
      final phone = await _resolveCustomerPhone(realThread);
      debugPrint(
        '[ChatScreen] Bấm Duyệt -> tạo/lấy KH "$customerName" (SĐT: $phone) & createQuotation (product=$product, qty=$qty, price=$price)',
      );
      final partnerId = await OdooRpcService.instance.createCustomer(
        name: customerName,
        phone: phone,
      );
      final quotation = await OdooRpcService.instance.createQuotation(
        partnerId: partnerId,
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
            content: Text(
              'Đã tạo báo giá $orderCode cho "$customerName" trên Odoo!',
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

    if (realThread != null) {
      await ZaloOaService.instance.sendTextMessage(
        userId: realThread.userId,
        text: replyText,
      );
      if (!mounted) return;
      setState(() {
        final current =
            List<ZaloBridgeMessage>.from(
              _realOaMessages[realThread.userId] ?? const [],
            )..add(
              ZaloBridgeMessage(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                senderName: customerName,
                text: replyText,
                time: _nowTime(),
                fromZalo: false,
                kind: 'quote_qr',
              ),
            );
        _realOaMessages[realThread.userId] = current;
      });
      return;
    }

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
    final info = _resolveActiveOrderInfo();
    final txCode = receiptMsg.meta?['txCode']?.toString() ?? 'Xác nhận kế toán';
    final amount = receiptMsg.meta?['amount']?.toString() ?? info.depositText;

    setState(() => _verifiedReceiptIds.add(receiptMsg.id));

    // Khi xác nhận đã chuyển khoản thành công -> Tạo/lấy Khách hàng & Chốt đúng mã SO trên Odoo
    String orderCode = info.orderCode;
    final product = info.product;
    final quantity = info.quantity;
    final realThread = _selectedConversationItem.realOaThread;
    try {
      final phone = await _resolveCustomerPhone(realThread);
      final targetQuotationId =
          _odooQuotationId ??
          await OdooRpcService.instance.findQuotationIdByName(orderCode);
      debugPrint(
        '[ChatScreen] Xác nhận cọc -> gọi Odoo createCustomer("$customerName", phone="$phone") + createSaleOrder(existingQuotationId=$targetQuotationId, orderCode=$orderCode)',
      );
      final partnerId = await OdooRpcService.instance.createCustomer(
        name: customerName,
        phone: phone,
      );
      final so = await OdooRpcService.instance.createSaleOrder(
        partnerId: partnerId,
        productName: product,
        quantity: quantity.toDouble(),
        unitPrice: info.unitPrice.toDouble(),
        existingQuotationId: targetQuotationId,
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

    if (realThread != null) {
      await ZaloOaService.instance.sendTextMessage(
        userId: realThread.userId,
        text: replyText,
      );
      if (!mounted) return;
      setState(() {
        final current =
            List<ZaloBridgeMessage>.from(
              _realOaMessages[realThread.userId] ?? const [],
            )..add(
              ZaloBridgeMessage(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                senderName: customerName,
                text: replyText,
                time: _nowTime(),
                fromZalo: false,
                kind: 'confirmed',
                timestampMs: DateTime.now().millisecondsSinceEpoch,
              ),
            );
        _realOaMessages[realThread.userId] = current;
      });
      _scrollZaloToBottom();
      return;
    }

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
              IconButton(
                tooltip: 'Tải tin nhắn Zalo OA',
                visualDensity: VisualDensity.compact,
                onPressed: _isLoadingOaThreads
                    ? null
                    : () => _loadRealZaloThreads(),
                icon: _isLoadingOaThreads
                    ? SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: contentTheme.primary,
                        ),
                      )
                    : Icon(
                        RemixIcons.refresh_line,
                        color: contentTheme.secondary,
                        size: 18,
                      ),
              ),
            ],
          ),
          if (_oaError != null) ...[
            MySpacing.height(6),
            MyText.labelSmall(
              _oaError!,
              color: contentTheme.danger,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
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
        onTap: () {
          setState(() {
            _selectedConversation = index;
            _mobileShowChat = true;
          });
          if (conversation.realOaThread != null) {
            _loadRealOaMessages(conversation.realOaThread!);
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: conversation.hasZaloBadge
                    ? const Color(0xff0088ff).withValues(alpha: 0.14)
                    : contentTheme.primary.withValues(alpha: 0.14),
                backgroundImage:
                    (conversation.realOaThread != null &&
                        conversation.realOaThread!.avatarUrl.isNotEmpty)
                    ? NetworkImage(conversation.realOaThread!.avatarUrl)
                    : null,
                child:
                    (conversation.realOaThread != null &&
                        conversation.realOaThread!.avatarUrl.isNotEmpty)
                    ? null
                    : MyText.labelSmall(
                        conversation.initials,
                        color: conversation.hasZaloBadge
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
                        if (conversation.badgeLabel != null) ...[
                          MySpacing.width(4),
                          MyContainer(
                            padding: MySpacing.xy(5, 1),
                            borderRadiusAll: 4,
                            color: const Color(
                              0xff0088ff,
                            ).withValues(alpha: 0.14),
                            child: MyText.labelSmall(
                              conversation.badgeLabel!,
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
  final String? badgeLabel;
  final bool isMockZalo;
  final ZaloOaThread? realOaThread;

  const _Conversation({
    required this.initials,
    required this.title,
    required this.preview,
    required this.time,
    this.badgeLabel,
    this.isMockZalo = false,
    this.realOaThread,
  });

  bool get hasZaloBadge => badgeLabel != null;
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
