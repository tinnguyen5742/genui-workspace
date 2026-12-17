import 'package:flutter/material.dart';
import 'package:flutter_core/genui/models/genui_models.dart';
import 'package:flutter_core/genui/services/genui_transport.dart';
import 'package:get/get.dart';

class GenUiChatController extends GetxController {
  GenUiTransport transport;

  GenUiChatController({GenUiTransport? transport})
      : transport = transport ?? MockGenUiTransport();

  final TextEditingController inputController = TextEditingController();
  final ScrollController scrollController = ScrollController();

  final List<GenUiMessage> messages = [];
  bool isLoading = false;

  final List<String> quickPrompts = const [
    'Xem KPI & Biểu đồ',
    'Danh sách đơn hàng',
    'Tạo form công việc',
    'Mở nhanh chức năng',
  ];

  @override
  void onInit() {
    super.onInit();
    _addWelcomeMessage();
  }

  void _addWelcomeMessage() {
    messages.add(
      GenUiMessage(
        id: 'welcome',
        isUser: false,
        text:
            'Xin chào! Mình là GenUI Assistant (${transport.modeLabel}). Bạn muốn xem báo cáo, bảng dữ liệu, tạo biểu mẫu hay mở nhanh chức năng nào?',
        surface: const GenUiSurfacePayload(
          surfaceId: 'welcome_surface',
          components: [
            GenUiComponentNode(
              type: 'quick_actions',
              props: {
                'actions': [
                  {'label': 'Xem KPI & Biểu đồ', 'prompt': 'Xem KPI & Biểu đồ'},
                  {'label': 'Danh sách đơn hàng', 'prompt': 'Danh sách đơn hàng'},
                  {'label': 'Tạo form công việc', 'prompt': 'Tạo form công việc'},
                ],
              },
            ),
          ],
        ),
        timestamp: DateTime.now(),
      ),
    );
  }

  Future<void> sendText([String? customText]) async {
    final text = (customText ?? inputController.text).trim();
    if (text.isEmpty || isLoading) return;

    if (customText == null) {
      inputController.clear();
    }

    messages.add(
      GenUiMessage(
        id: 'u_${DateTime.now().millisecondsSinceEpoch}',
        isUser: true,
        text: text,
        timestamp: DateTime.now(),
      ),
    );
    isLoading = true;
    update();
    _scrollToBottom();

    try {
      final response = await transport.sendMessage(
        prompt: text,
        history: messages,
      );
      messages.add(
        GenUiMessage(
          id: 'a_${DateTime.now().millisecondsSinceEpoch}',
          isUser: false,
          text: response.text,
          surface: response.surface,
          timestamp: DateTime.now(),
        ),
      );
    } catch (e) {
      messages.add(
        GenUiMessage(
          id: 'err_${DateTime.now().millisecondsSinceEpoch}',
          isUser: false,
          text: 'Không thể kết nối GenUI: $e',
          isError: true,
          timestamp: DateTime.now(),
        ),
      );
    } finally {
      isLoading = false;
      update();
      _scrollToBottom();
    }
  }

  Future<void> handleAction(GenUiUserAction action) async {
    if (isLoading) return;

    messages.add(
      GenUiMessage(
        id: 'ua_${DateTime.now().millisecondsSinceEpoch}',
        isUser: true,
        text: 'Đã gửi: ${action.label}',
        timestamp: DateTime.now(),
      ),
    );
    isLoading = true;
    update();
    _scrollToBottom();

    try {
      final response = await transport.sendMessage(
        prompt: action.label,
        history: messages,
        action: action,
      );
      messages.add(
        GenUiMessage(
          id: 'aa_${DateTime.now().millisecondsSinceEpoch}',
          isUser: false,
          text: response.text,
          surface: response.surface,
          timestamp: DateTime.now(),
        ),
      );
    } catch (e) {
      messages.add(
        GenUiMessage(
          id: 'err_${DateTime.now().millisecondsSinceEpoch}',
          isUser: false,
          text: 'Lỗi xử lý hành động: $e',
          isError: true,
          timestamp: DateTime.now(),
        ),
      );
    } finally {
      isLoading = false;
      update();
      _scrollToBottom();
    }
  }

  void clearChat() {
    messages.clear();
    _addWelcomeMessage();
    update();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.jumpTo(0.0);
      }
    });
  }

  @override
  void onClose() {
    inputController.dispose();
    scrollController.dispose();
    super.onClose();
  }
}
