import 'package:flutter_core/models/identifier_model.dart';

class User extends IdentifierModel {
  final String username, firstName, lastName;

  User(super.id, this.username, this.firstName, this.lastName);

  String get name => "$firstName $lastName";
}
