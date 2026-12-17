import 'package:flutter/material.dart';
import 'package:flutter_core/helper/utils/ui_mixins.dart';
import 'package:flutter_core/helper/utils/my_shadow.dart';
import 'package:flutter_core/helper/widgets/my_card.dart';
import 'package:flutter_core/helper/widgets/my_spacing.dart';
import 'package:flutter_core/helper/widgets/my_text.dart';
import 'package:flutter_core/views/layout/widget/navigation_item.dart';
import 'package:get/get.dart';
import 'package:remixicon/remixicon.dart';

class LeftBar extends StatefulWidget {
  final bool isCondensed;

  const LeftBar({super.key, this.isCondensed = false});

  @override
  State<LeftBar> createState() => _LeftBarState();
}

class _LeftBarState extends State<LeftBar> with UIMixin {
  @override
  Widget build(BuildContext context) {
    final condensed = widget.isCondensed;

    return SafeArea(
      child: MyCard(
        paddingAll: 0,
        shadow: MyShadow(
          position: MyShadowPosition.centerRight,
          elevation: 0.2,
        ),
        child: AnimatedContainer(
          decoration: BoxDecoration(
            color: leftBarTheme.background,
            border: Border(
              right: BorderSide(color: contentTheme.cardBorder, width: 1),
            ),
          ),
          width: condensed ? 76 : 208,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 70,
                child: Center(
                  child: InkWell(
                    onTap: () => Get.offAllNamed('/chat'),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset('assets/logo_ps.png', height: 28),
                        if (!condensed) ...[
                          MySpacing.width(10),
                          MyText.titleMedium(
                            'PAIA',
                            fontWeight: 600,
                            color: leftBarTheme.onBackground,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Divider(
                height: 1,
                color: leftBarTheme.onBackground.withAlpha(20),
              ),
              Expanded(
                child: ListView(
                  padding: MySpacing.xy(2, 2),
                  children: [
                    NavigationItem(
                      iconData: RemixIcons.dashboard_line,
                      title: 'Tổng quan',
                      isCondensed: condensed,
                      route: '/dashboard',
                    ),
                    NavigationItem(
                      iconData: RemixIcons.message_3_line,
                      title: 'Chat',
                      isCondensed: condensed,
                      route: '/chat',
                    ),
                    NavigationItem(
                      iconData: RemixIcons.team_line,
                      title: 'Khách hàng',
                      isCondensed: condensed,
                      route: '/customers',
                    ),
                    NavigationItem(
                      iconData: RemixIcons.settings_3_line,
                      title: 'Cấu hình',
                      isCondensed: condensed,
                      route: '/settings',
                    ),
                    // NavigationItem(
                    //   iconData: RemixIcons.more_line,
                    //   title: 'Thêm',
                    //   isCondensed: condensed,
                    // ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: leftBarTheme.onBackground.withAlpha(20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
