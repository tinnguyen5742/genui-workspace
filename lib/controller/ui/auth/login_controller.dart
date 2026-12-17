import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_core/controller/my_controller.dart';
import 'package:flutter_core/helper/services/auth_services.dart';
import 'package:flutter_core/helper/widgets/my_form_validator.dart';
import 'package:flutter_core/helper/widgets/my_validators.dart';

class LoginController extends MyController {
  MyFormValidator basicValidator = MyFormValidator();

  bool loading = false;
  bool rememberMe = false;

  final String _dummyUsername = "username";
  final String _dummyPassword = "password";

  @override
  void onInit() {
    super.onInit();
    basicValidator.addField(
      'username',
      required: true,
      label: "Tài khoản",
      validators: [MyUsernameValidator()],
      controller: TextEditingController(text: _dummyUsername),
    );

    basicValidator.addField(
      'password',
      required: true,
      label: "Mật khẩu",
      validators: [MyLengthValidator(min: 3, max: 20)],
      controller: TextEditingController(text: _dummyPassword),
    );
  }

  // Services
  Future<void> onLogin() async {
    if (basicValidator.validateForm()) {
      debugPrint("Login with data: ${basicValidator.getData()}");
      loading = true;
      update();
      var errors = await AuthService.loginUser(basicValidator.getData());
      if (errors != null) {
        debugPrint("Login errors: $errors");
        basicValidator.addErrors(errors);
        basicValidator.validateForm();
        basicValidator.clearErrors();
      } else {
        String nextUrl =
            Uri.parse(
              ModalRoute.of(Get.context!)?.settings.name ?? "",
            ).queryParameters['next'] ??
            "/dashboard";
        Get.toNamed(nextUrl);
      }
      loading = false;
      update();
    }
  }

  void goToForgotPassword() {
    Get.toNamed('/auth/recover_password');
  }

  void gotoSignUp() {
    Get.toNamed('/auth/sign_up');
  }
}
