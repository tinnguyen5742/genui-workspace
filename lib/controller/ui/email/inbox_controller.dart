import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_core/controller/my_controller.dart';
import 'package:flutter_core/helper/widgets/my_text_style.dart';
import 'package:flutter_core/models/email_model.dart';

class InboxController extends MyController {
  List<EmailModel> emails = [];

  final editorTextStyle =
  MyTextStyle.bodyMedium(fontWeight: 600, textStyle: GoogleFonts.poppins());

  @override
  void onInit() {
    EmailModel.dummyList.then((value) {
      emails = value;
      update();
    });
    super.onInit();
  }

  void onCheckMail(EmailModel mail) {
    mail.isCheckMail = !mail.isCheckMail;
    update();
  }

  void gotoDetailScreen() {
    Get.toNamed('/email/read');
  }
}