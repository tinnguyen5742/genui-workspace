import 'package:flutter/material.dart';
import 'package:flutter_core/genui/widgets/genui_chat_drawer.dart';
import 'package:flutter_core/genui/controller/genui_chat_controller.dart';
import 'package:flutter_core/helper/theme/app_notifier.dart';
import 'package:flutter_core/helper/utils/ui_mixins.dart';
import 'package:flutter_core/helper/widgets/my_spacing.dart';
import 'package:flutter_core/helper/widgets/my_text.dart';
import 'package:flutter_core/views/layout/layout.dart';
import 'package:flutter_core/widgets/app_input.dart';
import 'package:provider/provider.dart';
import 'package:remixicon/remixicon.dart';
import 'package:get/get.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with UIMixin {
  int _selectedConversation = 0;
  bool _mobileShowChat = true;
  String _query = '';

  static const _conversations = [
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
    return GenUiChatDrawer(
      embedded: true,
      title: '${_conversations[_selectedConversation].title} · Agent',
      onBack: onBack,
    );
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
                    _selectedConversation = 0;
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

  List<int> get _visibleConversationIndices =>
      List.generate(_conversations.length, (index) => index).where((index) {
        final conversation = _conversations[index];
        return conversation.title.toLowerCase().contains(_query) ||
            conversation.preview.toLowerCase().contains(_query);
      }).toList();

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
                backgroundColor: contentTheme.primary.withValues(alpha: 0.14),
                child: MyText.labelSmall(
                  conversation.initials,
                  color: contentTheme.primary,
                  fontWeight: 600,
                ),
              ),
              MySpacing.width(10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MyText.bodySmall(
                      conversation.title,
                      fontWeight: 600,
                      maxLines: 1,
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

  const _Conversation({
    required this.initials,
    required this.title,
    required this.preview,
    required this.time,
  });
}
