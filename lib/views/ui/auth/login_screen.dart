import 'package:flutter/material.dart';
import 'package:get/get.dart';
// import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:flutter_core/controller/ui/auth/login_controller.dart';
import 'package:flutter_core/helper/utils/ui_mixins.dart';
// import 'package:flutter_core/helper/widgets/my_button.dart';
import 'package:flutter_core/helper/widgets/my_container.dart';
import 'package:flutter_core/helper/widgets/my_spacing.dart';
import 'package:flutter_core/helper/widgets/my_text.dart';
import 'package:flutter_core/helper/widgets/my_text_style.dart';
// import 'package:flutter_core/images.dart';
import 'package:flutter_core/views/layout/auth_layout.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with UIMixin {
  late LoginController controller;

  @override
  void initState() {
    controller = Get.put(LoginController());
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder(
      init: controller,
      tag: 'login_controller',
      builder: (controller) {
        return AuthLayout(
          child: Column(
            children: [
              MyContainer(
                padding: MySpacing.xy(24, 28),
                child: Form(
                  key: controller.basicValidator.formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Center(child: Image.asset(Images.logoDark, height: 30)),
                      MySpacing.height(24),
                      Center(
                        child: MyText.titleLarge(
                          "Ps Dashboard BOD",
                          fontWeight: 600,
                          muted: true,
                        ),
                      ),
                      MySpacing.height(12),
                      Center(
                        child: MyText.bodyMedium(
                          "Vui lòng đăng nhập để tiếp tục !",
                        ),
                      ),
                      MySpacing.height(40),
                      MyText.bodyMedium("Username", fontWeight: 600),
                      MySpacing.height(8),
                      TextFormField(
                        validator: controller.basicValidator.getValidation(
                          'username',
                        ),
                        controller: controller.basicValidator.getController(
                          'username',
                        ),
                        keyboardType: TextInputType.emailAddress,
                        style: MyTextStyle.bodyMedium(),
                        decoration: InputDecoration(
                          hintText: "Tài khoản",
                          hintStyle: MyTextStyle.bodySmall(xMuted: true),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(6)),
                            borderSide: BorderSide(
                              width: 1,
                              strokeAlign: 0,
                              color: colorScheme.onSurface.withAlpha(80),
                            ),
                          ),
                          contentPadding: MySpacing.all(16),
                          isDense: true,
                          isCollapsed: true,
                          floatingLabelBehavior: FloatingLabelBehavior.never,
                        ),
                      ),
                      MySpacing.height(16),
                      MyText.bodyMedium("Mật khẩu", fontWeight: 600),
                      MySpacing.height(8),
                      TextFormField(
                        validator: controller.basicValidator.getValidation(
                          'password',
                        ),
                        controller: controller.basicValidator.getController(
                          'password',
                        ),
                        keyboardType: TextInputType.visiblePassword,
                        style: MyTextStyle.bodyMedium(xMuted: true),
                        decoration: InputDecoration(
                          hintText: "Mật khẩu",
                          hintStyle: MyTextStyle.bodySmall(xMuted: true),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(6)),
                            borderSide: BorderSide(
                              width: 1,
                              strokeAlign: 0,
                              color: colorScheme.onSurface.withAlpha(80),
                            ),
                          ),
                          contentPadding: MySpacing.all(16),
                          isCollapsed: true,
                          isDense: true,
                          floatingLabelBehavior: FloatingLabelBehavior.never,
                        ),
                      ),
                      MySpacing.height(12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Theme(
                                data: ThemeData(
                                  visualDensity: VisualDensity.compact,
                                ),
                                child: Checkbox(
                                  visualDensity: VisualDensity.compact,
                                  value: controller.rememberMe,
                                  onChanged: (bool? value) {
                                    setState(() {
                                      controller.rememberMe = value ?? false;
                                    });
                                  },
                                ),
                              ),
                              MyText.bodyMedium('Remember me', fontWeight: 600),
                            ],
                          ),
                          // Row(
                          //   children: [
                          //     Icon(
                          //       MdiIcons.lock,
                          //       size: 16,
                          //       color: contentTheme.secondary,
                          //     ),
                          //     MySpacing.width(4),
                          //     MyButton.text(
                          //       onPressed: controller.goToForgotPassword,
                          //       elevation: 0,
                          //       padding: MySpacing.xy(0, 0),
                          //       splashColor: contentTheme.secondary.withValues(
                          //         alpha: 0.1,
                          //       ),
                          //       child: MyText.bodyMedium(
                          //         'Forgot your Password?',
                          //         color: contentTheme.secondary,
                          //       ),
                          //     ),
                          //   ],
                          // ),
                        ],
                      ),
                      MySpacing.height(16),
                      MyContainer(
                        onTap: controller.loading ? null : controller.onLogin,
                        color: controller.loading
                            ? contentTheme.primary.withValues(
                                alpha: 0.7,
                              ) // Làm mờ màu khi đang loading
                            : contentTheme.primary,
                        borderRadiusAll: 6,
                        paddingAll: 12,
                        child: Center(
                          child: controller.loading
                              ? SizedBox(
                                  height: 20, // Chiều cao của hiệu ứng loading
                                  width: 20, // Chiều rộng của hiệu ứng loading
                                  child: CircularProgressIndicator(
                                    color: contentTheme
                                        .onDark, // Màu của vòng tròn loading
                                    strokeWidth: 2,
                                  ),
                                )
                              : MyText.bodyMedium(
                                  "Log in",
                                  color: contentTheme.onDark,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              MySpacing.height(16),
              // Row(
              //   mainAxisAlignment: MainAxisAlignment.center,
              //   children: [
              //     MyText.bodyMedium("Don't have an account?", color: contentTheme.background),
              //     MySpacing.width(12),
              //     InkWell(
              //       onTap: () => controller.gotoSignUp(),
              //       splashColor: Colors.transparent,
              //       focusColor: Colors.transparent,
              //       highlightColor: Colors.transparent,
              //       child: MyText.bodyMedium("Register", fontWeight: 700, color: contentTheme.primary),
              //     ),
              //   ],
              // ),
            ],
          ),
        );
      },
    );
  }
}
