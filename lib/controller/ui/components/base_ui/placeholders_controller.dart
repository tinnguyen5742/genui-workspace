import 'package:flutter_core/controller/my_controller.dart';
import 'package:flutter_core/helper/widgets/my_text_utils.dart';

class PlaceholdersController extends MyController {
  List<String> dummyTexts = List.generate(12, (index) => MyTextUtils.getDummyText(60));
}
