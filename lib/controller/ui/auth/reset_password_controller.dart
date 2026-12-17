import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_core/controller/my_controller.dart';
import 'package:flutter_core/helper/services/auth_services.dart';
import 'package:flutter_core/helper/widgets/my_form_validator.dart';
import 'package:flutter_core/helper/widgets/my_validators.dart';

class ResetPasswordController extends MyController {
  MyFormValidator basicValidator = MyFormValidator();

  @override
  void onInit() {
    super.onInit();
    basicValidator.addField(
      'email',
      required: true,
      label: "Email",
      validators: [MyEmailValidator()],
      controller: TextEditingController(text: "demo@gmail.com"),
    );
  }

  Future<void> onLogin() async {
    if (basicValidator.validateForm()) {
      update();
      var errors = await AuthService.loginUser(basicValidator.getData());
      if (errors != null) {
        basicValidator.validateForm();
        basicValidator.clearErrors();
      }
      Get.toNamed('/dashboard');
      update();
    }
  }

  void gotoLogIn() {
    Get.offNamed('/auth/login');
  }
}