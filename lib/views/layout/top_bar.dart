import 'package:flutter/material.dart';
import 'package:flutter_core/helper/localization/language.dart';
import 'package:flutter_core/helper/theme/app_notifier.dart';
import 'package:flutter_core/helper/theme/theme_customizer.dart';
import 'package:flutter_core/helper/utils/my_shadow.dart';
import 'package:flutter_core/helper/utils/ui_mixins.dart';
import 'package:flutter_core/helper/widgets/my_button.dart';
import 'package:flutter_core/helper/widgets/my_card.dart';
import 'package:flutter_core/helper/widgets/my_container.dart';
import 'package:flutter_core/helper/widgets/my_spacing.dart';
import 'package:flutter_core/helper/widgets/my_text.dart';
import 'package:flutter_core/widgets/app_input.dart';
import 'package:flutter_core/widgets/custom_pop_menu.dart';
import 'package:provider/provider.dart';
import 'package:remixicon/remixicon.dart';

class TopBar extends StatefulWidget {
  final VoidCallback? onMenuTap;

  const TopBar({super.key, this.onMenuTap});

  @override
  State<TopBar> createState() => _TopBarState();
}

class _TopBarState extends State<TopBar> with UIMixin {
  Function? _hideLanguageMenu;

  @override
  Widget build(BuildContext context) {
    final isDarkMode = ThemeCustomizer.instance.theme == ThemeMode.dark;

    return MyCard(
      shadow: MyShadow(position: MyShadowPosition.bottomRight, elevation: 0.5),
      height: 70,
      borderRadiusAll: 0,
      padding: MySpacing.x(12),
      color: topBarTheme.background,
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            IconButton(
              tooltip: 'Thu gọn menu',
              onPressed: widget.onMenuTap ?? ThemeCustomizer.toggleLeftBarCondensed,
              icon: Icon(
                RemixIcons.menu_2_line,
                color: topBarTheme.onBackground,
              ),
            ),
            const SizedBox(width: 12),
            // _buildOrganizationPicker(),
            // const SizedBox(width: 24),
            if (constraints.maxWidth > 640)
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: AppInput(
                    hintText: 'Tìm việc, khách hàng, agent...',
                    prefixIcon: Icon(
                      RemixIcons.search_line,
                      size: 17,
                      color: contentTheme.cardTextMuted,
                    ),
                  ),
                ),
              )
            else
              const Spacer(),

            const SizedBox(width: 12),
            _buildLanguagePicker(),
            IconButton(
              tooltip: isDarkMode ? 'Chế độ sáng' : 'Chế độ tối',
              onPressed: () => ThemeCustomizer.setTheme(
                isDarkMode ? ThemeMode.light : ThemeMode.dark,
              ),
              icon: Icon(
                isDarkMode ? RemixIcons.sun_line : RemixIcons.moon_line,
                color: topBarTheme.onBackground,
                size: 19,
              ),
            ),
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 15,
              backgroundColor: contentTheme.primary.withValues(alpha: 0.12),
              child: MyText.labelSmall(
                'AD',
                color: contentTheme.primary,
                fontWeight: 600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrganizationPicker() {
    return PopupMenuButton<String>(
      tooltip: 'Chọn tổ chức',
      itemBuilder: (context) => const [
        PopupMenuItem(value: 'farm', child: Text('Trại cá giống Minh Triết')),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: contentTheme.primary.withValues(alpha: 0.12),
            child: MyText.labelSmall(
              'T',
              color: contentTheme.primary,
              fontWeight: 600,
            ),
          ),
          MySpacing.width(10),
          MyText.bodySmall('Trại cá giống Minh Triết', fontWeight: 600),
          MySpacing.width(4),
          const Icon(RemixIcons.arrow_down_s_line, size: 15),
        ],
      ),
    );
  }

  Widget _buildLanguagePicker() {
    return CustomPopupMenu(
      backdrop: true,
      onChange: (_) {},
      hideFn: (hide) => _hideLanguageMenu = hide,
      menu: Padding(
        padding: MySpacing.all(8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LanguageFlag(
            language: ThemeCustomizer.instance.currentLanguage,
            width: 24,
            height: 18,
          ),
        ),
      ),
      menuBuilder: (_) => MyContainer.bordered(
        padding: MySpacing.xy(8, 8),
        width: 150,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: Language.languages
              .map(
                (language) => MyButton.text(
                  padding: MySpacing.xy(8, 6),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onPressed: () async {
                    _hideLanguageMenu?.call();
                    await Provider.of<AppNotifier>(
                      context,
                      listen: false,
                    ).changeLanguage(language);
                  },
                  child: Row(
                    children: [
                      LanguageFlag(language: language, width: 18, height: 14),
                      MySpacing.width(8),
                      MyText.labelMedium(language.languageName),
                    ],
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}
