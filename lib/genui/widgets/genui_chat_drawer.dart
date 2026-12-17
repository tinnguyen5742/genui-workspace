import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_core/genui/catalog/genui_catalog.dart';
import 'package:flutter_core/genui/controller/genui_chat_controller.dart';
import 'package:flutter_core/genui/models/genui_models.dart';
import 'package:flutter_core/helper/theme/admin_theme.dart';
import 'package:flutter_core/helper/widgets/my_container.dart';
import 'package:flutter_core/helper/widgets/my_spacing.dart';
import 'package:flutter_core/helper/widgets/my_text.dart';
import 'package:get/get.dart';
import 'package:remixicon/remixicon.dart';

class GenUiChatDrawer extends StatefulWidget {
  const GenUiChatDrawer({super.key});

  @override
  State<GenUiChatDrawer> createState() => _GenUiChatDrawerState();
}

class _GenUiChatDrawerState extends State<GenUiChatDrawer> {
  late final GenUiChatController _controller;

  @override
  void initState() {
    super.initState();
    _controller = Get.isRegistered<GenUiChatController>()
        ? Get.find<GenUiChatController>()
        : Get.put(GenUiChatController(), permanent: true);
    _controller.jumpToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final drawerWidth = math.min(screenWidth * 0.92, 430.0);
    final contentTheme = AdminTheme.theme.contentTheme;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Drawer(
        width: drawerWidth,
        backgroundColor: contentTheme.background,
        child: SafeArea(
          child: GetBuilder<GenUiChatController>(
            init: _controller,
            builder: (ctrl) {
              return Column(
                children: [
                  _buildHeader(context, ctrl, contentTheme),
                  const Divider(height: 1),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ListView.builder(
                        controller: ctrl.scrollController,
                        reverse: true,
                        shrinkWrap: true,
                        padding: MySpacing.all(14),
                        itemCount:
                            ctrl.messages.length + (ctrl.isLoading ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (ctrl.isLoading) {
                            if (index == 0) {
                              return _buildTypingIndicator(contentTheme);
                            }
                            final msg =
                                ctrl.messages[ctrl.messages.length - index];
                            return _buildMessageItem(
                              context,
                              ctrl,
                              msg,
                              contentTheme,
                            );
                          }
                          final msg =
                              ctrl.messages[ctrl.messages.length - 1 - index];
                          return _buildMessageItem(
                            context,
                            ctrl,
                            msg,
                            contentTheme,
                          );
                        },
                      ),
                    ),
                  ),
                  _buildQuickPromptsBar(ctrl, contentTheme),
                  const Divider(height: 1),
                  _buildInputBar(ctrl, contentTheme),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    GenUiChatController ctrl,
    ContentTheme contentTheme,
  ) {
    return Container(
      padding: MySpacing.xy(14, 12),
      color: contentTheme.cardBackground,
      child: Row(
        children: [
          MyContainer.rounded(
            paddingAll: 8,
            color: contentTheme.primary.withAlpha(30),
            child: Icon(
              RemixIcons.robot_2_line,
              size: 20,
              color: contentTheme.primary,
            ),
          ),
          MySpacing.width(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MyText.titleSmall('GenUI Assistant', fontWeight: 700),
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
                      ctrl.transport.modeLabel,
                      muted: true,
                      fontSize: 11,
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Làm mới hội thoại',
            onPressed: ctrl.clearChat,
            icon: Icon(
              RemixIcons.refresh_line,
              size: 18,
              color: contentTheme.onBackground,
            ),
          ),
          IconButton(
            tooltip: 'Đóng',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: Icon(
              RemixIcons.close_line,
              size: 20,
              color: contentTheme.onBackground,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageItem(
    BuildContext context,
    GenUiChatController ctrl,
    GenUiMessage msg,
    ContentTheme contentTheme,
  ) {
    if (msg.isUser) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12, left: 40),
        child: Align(
          alignment: Alignment.centerRight,
          child: MyContainer(
            padding: MySpacing.xy(12, 9),
            borderRadiusAll: 12,
            color: contentTheme.primary,
            child: MyText.bodySmall(
              msg.text,
              color: contentTheme.onPrimary,
              fontSize: 13,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14, right: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MyContainer.bordered(
            padding: MySpacing.all(12),
            borderRadiusAll: 12,
            color: msg.isError
                ? contentTheme.danger.withAlpha(20)
                : contentTheme.cardBackground,
            borderColor: msg.isError ? contentTheme.danger : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (msg.text.isNotEmpty)
                  MyText.bodySmall(
                    msg.text,
                    fontSize: 13,
                    color: msg.isError ? contentTheme.danger : null,
                  ),
                if (msg.surface != null) ...[
                  if (msg.text.isNotEmpty) MySpacing.height(10),
                  GenUiSurface(
                    payload: msg.surface!,
                    onAction: ctrl.handleAction,
                    onPrompt: ctrl.sendText,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator(ContentTheme contentTheme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          MyContainer.bordered(
            padding: MySpacing.xy(12, 8),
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
                MyText.bodySmall('AI đang dựng giao diện...', muted: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickPromptsBar(
    GenUiChatController ctrl,
    ContentTheme contentTheme,
  ) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: MySpacing.xy(12, 4),
        itemCount: ctrl.quickPrompts.length,
        separatorBuilder: (_, _) => MySpacing.width(6),
        itemBuilder: (context, index) {
          final prompt = ctrl.quickPrompts[index];
          return InkWell(
            onTap: () => ctrl.sendText(prompt),
            borderRadius: BorderRadius.circular(16),
            child: MyContainer.bordered(
              padding: MySpacing.xy(10, 4),
              borderRadiusAll: 16,
              color: contentTheme.cardBackground,
              child: Center(
                child: MyText.labelSmall(prompt, fontSize: 11),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInputBar(
    GenUiChatController ctrl,
    ContentTheme contentTheme,
  ) {
    return Container(
      padding: MySpacing.all(10),
      color: contentTheme.cardBackground,
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: ctrl.inputController,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => ctrl.sendText(),
              style: const TextStyle(fontSize: 13.5),
              decoration: InputDecoration(
                hintText: 'Hỏi AI hoặc yêu cầu tạo UI...',
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ),
          MySpacing.width(8),
          Material(
            color: contentTheme.primary,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: ctrl.isLoading ? null : () => ctrl.sendText(),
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
    );
  }
}
