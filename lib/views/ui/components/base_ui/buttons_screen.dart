import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_core/controller/ui/components/base_ui/buttons_controller.dart';
import 'package:flutter_core/helper/utils/my_shadow.dart';
import 'package:flutter_core/helper/utils/ui_mixins.dart';
import 'package:flutter_core/helper/widgets/my_breadcrumb.dart';
import 'package:flutter_core/helper/widgets/my_breadcrumb_item.dart';
import 'package:flutter_core/helper/widgets/my_button.dart';
import 'package:flutter_core/helper/widgets/my_card.dart';
import 'package:flutter_core/helper/widgets/my_container.dart';
import 'package:flutter_core/helper/widgets/my_flex.dart';
import 'package:flutter_core/helper/widgets/my_flex_item.dart';
import 'package:flutter_core/helper/widgets/my_spacing.dart';
import 'package:flutter_core/helper/widgets/my_text.dart';
import 'package:flutter_core/helper/widgets/responsive.dart';
import 'package:flutter_core/views/layout/layout.dart';

class ButtonsScreen extends StatefulWidget {
  const ButtonsScreen({super.key});

  @override
  State<ButtonsScreen> createState() => _ButtonsScreenState();
}

class _ButtonsScreenState extends State<ButtonsScreen> with UIMixin {
  ButtonsController controller = Get.put(ButtonsController());
  @override
  Widget build(BuildContext context) {
    return GetBuilder(
      init: controller,
      tag: 'buttons_controller',
      builder: (controller) {
        return Layout(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  MyText.titleMedium("Buttons", fontSize: 18, fontWeight: 600),
                  MyBreadcrumb(
                    children: [
                      MyBreadcrumbItem(name: 'Base UI'),
                      MyBreadcrumbItem(name: 'Buttons'),
                    ],
                  ),
                ],
              ),
              MySpacing.height(flexSpacing),
              MyFlex(
                wrapAlignment: WrapAlignment.start,
                wrapCrossAlignment: WrapCrossAlignment.start,
                children: [
                  MyFlexItem(
                    sizes: 'lg-6',
                    child: MyCard(
                      paddingAll: 0,
                      shadow: MyShadow(elevation: .5, position: MyShadowPosition.bottom),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MyContainer(

                            width: double.infinity,
                            borderRadiusAll: 0,
                            child: MyText.titleMedium("Elevated Button", fontWeight: 700, muted: true),
                          ),

                          Padding(
                            padding: MySpacing.all(20),
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                elevatedBtn("Primary", contentTheme.primary),
                                elevatedBtn("Secondary", contentTheme.secondary),
                                elevatedBtn("Success", contentTheme.success),
                                elevatedBtn("Warning", contentTheme.warning),
                                elevatedBtn("Info", contentTheme.info),
                                elevatedBtn("Danger", contentTheme.danger),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  MyFlexItem(
                    sizes: 'lg-6',
                    child: MyCard(
                      paddingAll: 0,
                      shadow: MyShadow(elevation: .5, position: MyShadowPosition.bottom),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MyContainer(

                            width: double.infinity,
                            borderRadiusAll: 0,
                            child: MyText.titleMedium("Elevated Rounded Button", fontWeight: 700, muted: true),
                          ),
                          Padding(
                            padding: MySpacing.all(20),
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                elevatedRoundedBtn("Primary", contentTheme.primary),
                                elevatedRoundedBtn("Secondary", contentTheme.secondary),
                                elevatedRoundedBtn("Success", contentTheme.success),
                                elevatedRoundedBtn("Warning", contentTheme.warning),
                                elevatedRoundedBtn("Info", contentTheme.info),
                                elevatedRoundedBtn("Danger", contentTheme.danger),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  MyFlexItem(
                    sizes: 'lg-6',
                    child: MyCard(
                      paddingAll: 0,
                      shadow: MyShadow(elevation: .5, position: MyShadowPosition.bottom),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MyContainer(

                            width: double.infinity,
                            borderRadiusAll: 0,
                            child: MyText.titleMedium("Flat Button", fontWeight: 700, muted: true),
                          ),
                          Padding(
                            padding: MySpacing.all(20),
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                buildFlatButton("Primary", contentTheme.primary),
                                buildFlatButton("Secondary", contentTheme.secondary),
                                buildFlatButton("Success", contentTheme.success),
                                buildFlatButton("Warning", contentTheme.warning),
                                buildFlatButton("Info", contentTheme.info),
                                buildFlatButton("Danger", contentTheme.danger),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  MyFlexItem(
                    sizes: 'lg-6',
                    child: MyCard(
                      paddingAll: 0,
                      shadow: MyShadow(elevation: .5, position: MyShadowPosition.bottom),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MyContainer(

                            width: double.infinity,
                            borderRadiusAll: 0,
                            child: MyText.titleMedium("Rounded Button", fontWeight: 700, muted: true),
                          ),

                          Padding(
                            padding: MySpacing.all(20),
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                roundedBtn("Primary", contentTheme.primary),
                                roundedBtn("Secondary", contentTheme.secondary),
                                roundedBtn("Success", contentTheme.success),
                                roundedBtn("Warning", contentTheme.warning),
                                roundedBtn("Info", contentTheme.info),
                                roundedBtn("Danger", contentTheme.danger),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  MyFlexItem(
                    sizes: 'lg-6',
                    child: MyCard(
                      paddingAll: 0,
                      shadow: MyShadow(elevation: .5, position: MyShadowPosition.bottom),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MyContainer(

                            width: double.infinity,
                            borderRadiusAll: 0,
                            child: MyText.titleMedium("Outline Button", fontWeight: 700, muted: true),
                          ),
                          Padding(
                            padding: MySpacing.all(20),
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                outLinedBtn("Primary", contentTheme.primary),
                                outLinedBtn("Secondary", contentTheme.secondary),
                                outLinedBtn("Success", contentTheme.success),
                                outLinedBtn("Warning", contentTheme.warning),
                                outLinedBtn("Info", contentTheme.info),
                                outLinedBtn("Danger", contentTheme.danger),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  MyFlexItem(
                    sizes: 'lg-6',
                    child: MyCard(
                      paddingAll: 0,
                      shadow: MyShadow(elevation: .5, position: MyShadowPosition.bottom),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MyContainer(

                            width: double.infinity,
                            borderRadiusAll: 0,
                            child: MyText.titleMedium("Outline Rounded Button", fontWeight: 700, muted: true),
                          ),
                          Padding(
                            padding: MySpacing.all(20),
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                outlinedRoundedBtn('Primary', contentTheme.primary),
                                outlinedRoundedBtn('Secondary', contentTheme.secondary),
                                outlinedRoundedBtn('Success', contentTheme.success),
                                outlinedRoundedBtn('Warning', contentTheme.warning),
                                outlinedRoundedBtn('Info', contentTheme.info),
                                outlinedRoundedBtn('Danger', contentTheme.danger),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  MyFlexItem(
                    sizes: 'lg-6',
                    child: MyCard(
                      paddingAll: 0,
                      shadow: MyShadow(elevation: .5, position: MyShadowPosition.bottom),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MyContainer(

                            width: double.infinity,
                            borderRadiusAll: 0,
                            child: MyText.titleMedium("Soft Button", fontWeight: 700, muted: true),
                          ),
                          Padding(
                            padding: MySpacing.all(20),
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                softBtn("Primary", contentTheme.primary),
                                softBtn("Secondary", contentTheme.secondary),
                                softBtn("Success", contentTheme.success),
                                softBtn("Warning", contentTheme.warning),
                                softBtn("Info", contentTheme.info),
                                softBtn("Danger", contentTheme.danger),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  MyFlexItem(
                    sizes: 'lg-6',
                    child: MyCard(
                      paddingAll: 0,
                      shadow: MyShadow(elevation: .5, position: MyShadowPosition.bottom),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MyContainer(

                            width: double.infinity,
                            borderRadiusAll: 0,
                            child: MyText.titleMedium("Soft Rounded Button", fontWeight: 700, muted: true),
                          ),

                          Padding(
                            padding: MySpacing.all(20),
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                softRoundedBtn("Primary", contentTheme.primary),
                                softRoundedBtn("Secondary", contentTheme.secondary),
                                softRoundedBtn("Success", contentTheme.success),
                                softRoundedBtn("Warning", contentTheme.warning),
                                softRoundedBtn("Info", contentTheme.info),
                                softRoundedBtn("Danger", contentTheme.danger),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  MyFlexItem(
                    sizes: 'lg-6',
                    child: MyCard(
                      paddingAll: 0,
                      shadow: MyShadow(elevation: .5, position: MyShadowPosition.bottom),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MyContainer(

                            width: double.infinity,
                            borderRadiusAll: 0,
                            child: MyText.titleMedium("Text Button", fontWeight: 700, muted: true),
                          ),
                          Padding(
                            padding: MySpacing.all(20),
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                textBtn("Primary", contentTheme.primary),
                                textBtn("Secondary", contentTheme.secondary),
                                textBtn("Success", contentTheme.success),
                                textBtn("Warning", contentTheme.warning),
                                textBtn("Info", contentTheme.info),
                                textBtn("Danger", contentTheme.danger),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  MyFlexItem(
                    sizes: 'lg-6',
                    child: MyCard(
                      paddingAll: 0,
                      shadow: MyShadow(elevation: .5, position: MyShadowPosition.bottom),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MyContainer(

                            width: double.infinity,
                            borderRadiusAll: 0,
                            child: MyText.titleMedium("Text Rounded Button", fontWeight: 700, muted: true),
                          ),

                          Padding(
                            padding: MySpacing.all(20),
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                textRoundedBtn("Primary", contentTheme.primary),
                                textRoundedBtn("Secondary", contentTheme.secondary),
                                textRoundedBtn("Success", contentTheme.success),
                                textRoundedBtn("Warning", contentTheme.warning),
                                textRoundedBtn("Info", contentTheme.info),
                                textRoundedBtn("Danger", contentTheme.danger),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  MyFlexItem(
                    sizes: 'lg-6',
                    child: MyCard(
                      paddingAll: 0,
                      shadow: MyShadow(elevation: .5, position: MyShadowPosition.bottom),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MyContainer(

                            width: double.infinity,
                            borderRadiusAll: 0,
                            child: MyText.titleMedium("Sized Button", fontWeight: 700, muted: true),
                          ),
                          Padding(
                            padding: MySpacing.all(20),
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              clipBehavior: Clip.antiAliasWithSaveLayer,
                              runAlignment: WrapAlignment.start,
                              alignment: WrapAlignment.start,
                              children: [
                                MyButton(
                                  onPressed: () {},
                                  elevation: 0,
                                  backgroundColor: contentTheme.primary,
                                  borderRadiusAll: 8,
                                  child: MyText.labelSmall('Small', color: contentTheme.onPrimary, fontWeight: 600),
                                ),
                                MyButton(
                                  onPressed: () {},
                                  elevation: 0,
                                  padding: MySpacing.xy(20, 16),
                                  backgroundColor: contentTheme.primary,
                                  borderRadiusAll: 8,
                                  child: MyText.bodySmall('Medium', color: contentTheme.onPrimary, fontWeight: 600),
                                ),
                                MyButton(
                                  onPressed: () {},
                                  elevation: 0,
                                  padding: MySpacing.xy(40, 24),
                                  backgroundColor: contentTheme.primary,
                                  borderRadiusAll: 8,
                                  child: MyText.bodySmall('Large', color: contentTheme.onPrimary, fontWeight: 600),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  MyFlexItem(
                    sizes: 'lg-6',
                    child: MyCard(
                      paddingAll: 0,
                      shadow: MyShadow(elevation: .5, position: MyShadowPosition.bottom),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MyContainer(

                            width: double.infinity,
                            borderRadiusAll: 0,
                            child: MyText.titleMedium("Button Group", fontWeight: 700, muted: true),
                          ),
                          Padding(
                            padding: MySpacing.all(20),
                            child: ToggleButtons(
                              splashColor: contentTheme.primary.withAlpha(48),
                              color: contentTheme.onBackground,
                              fillColor: contentTheme.primary.withAlpha(32),
                              selectedBorderColor: contentTheme.primary.withAlpha(48),
                              borderRadius: BorderRadius.all(Radius.circular(4)),
                              isSelected: controller.selected,
                              onPressed: controller.onSelect,
                              children: <Widget>[
                                Icon(Icons.wb_sunny_outlined, color: contentTheme.primary, size: 24),
                                Icon(Icons.dark_mode_outlined, color: contentTheme.primary, size: 24),
                                Icon(Icons.brightness_6_outlined, color: contentTheme.primary, size: 24),
                              ],
                            ),
                          ),
                          Padding(
                            padding: MySpacing.only(left: 23, bottom: 20),
                            child: ToggleButtons(
                              splashColor: contentTheme.primary.withAlpha(48),
                              color: contentTheme.onBackground,
                              fillColor: contentTheme.primary.withAlpha(32),
                              selectedBorderColor: contentTheme.primary.withAlpha(48),
                              borderRadius: BorderRadius.all(Radius.circular(4)),
                              isSelected: controller.selected,
                              onPressed: controller.onSelect,
                              children: <Widget>[
                                Padding(
                                  padding: MySpacing.x(16),
                                  child: Row(
                                    children: [
                                      Icon(Icons.wb_sunny_outlined, color: contentTheme.primary, size: 24),
                                      MySpacing.width(12),
                                      MyText.labelLarge('light', color: contentTheme.primary, fontWeight: 600),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: MySpacing.x(16),
                                  child: Row(
                                    children: [
                                      Icon(Icons.dark_mode_outlined, color: contentTheme.primary, size: 24),
                                      MySpacing.width(12),
                                      MyText.labelLarge('dark', color: contentTheme.primary, fontWeight: 600),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: MySpacing.x(16),
                                  child: Row(
                                    children: [
                                      Icon(Icons.brightness_6_outlined, color: contentTheme.primary, size: 24),
                                      MySpacing.width(12),
                                      MyText.labelLarge('system', color: contentTheme.primary, fontWeight: 600),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget elevatedBtn(String btnName, Color color) {
    return MyButton(
      onPressed: () {},
      elevation: 2,
      padding: MySpacing.xy(20, 16),
      backgroundColor: color,
      borderRadiusAll: 4,
      child: MyText.bodySmall(btnName, color: contentTheme.onPrimary, fontWeight: 600),
    );
  }

  Widget elevatedRoundedBtn(String btnName, Color color) {
    return MyButton(
      onPressed: () {},
      elevation: 2,
      padding: MySpacing.xy(20, 16),
      backgroundColor: color,
      borderRadiusAll: 20,
      child: MyText.bodySmall(btnName, color: contentTheme.onPrimary, fontWeight: 600),
    );
  }

  Widget buildFlatButton(String btnName, Color color) {
    return MyButton(
      onPressed: () {},
      elevation: 0,
      padding: MySpacing.xy(20, 16),
      backgroundColor: color,
      borderRadiusAll: 4,
      child: MyText.bodySmall(btnName, color: contentTheme.onPrimary, fontWeight: 600),
    );
  }

  Widget roundedBtn(String btnName, Color color) {
    return MyButton(
      onPressed: () {},
      elevation: 0,
      padding: MySpacing.xy(20, 16),
      backgroundColor: color,
      borderRadiusAll: 20,
      child: MyText.bodySmall(btnName, color: contentTheme.onPrimary, fontWeight: 600),
    );
  }

  Widget outLinedBtn(String btnName, Color color) {
    return MyButton.outlined(
      onPressed: () {},
      elevation: 0,
      padding: MySpacing.xy(20, 16),
      borderColor: color,
      splashColor: color.withValues(alpha: 0.1),
      borderRadiusAll: 4,
      child: MyText.bodySmall(btnName, color: color, fontWeight: 600),
    );
  }

  Widget outlinedRoundedBtn(String btnName, Color color) {
    return MyButton.outlined(
      onPressed: () {},
      elevation: 0,
      padding: MySpacing.xy(20, 16),
      borderColor: color,
      splashColor: color.withValues(alpha: 0.1),
      borderRadiusAll: 20,
      child: MyText.bodySmall(btnName, color: color, fontWeight: 600),
    );
  }

  Widget softBtn(String btnName, Color color) {
    return MyButton(
      onPressed: () {},
      elevation: 0,
      padding: MySpacing.xy(20, 16),
      borderColor: color,
      backgroundColor: color.withValues(alpha: 0.12),
      splashColor: color.withValues(alpha: 0.2),
      borderRadiusAll: 4,
      child: MyText.bodySmall(btnName, color: color, fontWeight: 600),
    );
  }

  Widget softRoundedBtn(String btnName, Color color) {
    return MyButton(
      onPressed: () {},
      elevation: 0,
      padding: MySpacing.xy(20, 16),
      borderColor: color,
      backgroundColor: color.withValues(alpha: 0.12),
      splashColor: color.withValues(alpha: 0.2),
      borderRadiusAll: 20,
      child: MyText.bodySmall(btnName, color: color, fontWeight: 600),
    );
  }

  Widget textBtn(String btnName, Color color) {
    return MyButton.text(
      onPressed: () {},
      padding: MySpacing.xy(20, 16),
      splashColor: color.withValues(alpha: 0.1),
      borderRadiusAll: 4,
      child: MyText.bodySmall(btnName, color: color, fontWeight: 600),
    );
  }

  Widget textRoundedBtn(String btnName, Color color) {
    return MyButton.text(
      onPressed: () {},
      elevation: 0,
      padding: MySpacing.xy(20, 16),
      splashColor: color.withValues(alpha: 0.1),
      borderRadiusAll: 20,
      child: MyText.bodySmall(btnName, color: color, fontWeight: 600),
    );
  }
}
