import 'package:flutter/cupertino.dart';
import 'package:flutter_core/views/ui/ai_config_screen.dart';
import 'package:flutter_core/views/ui/customers_screen.dart';
import 'package:flutter_core/views/ui/dashboard_screen.dart';
import 'package:flutter_core/views/ui/zalo_screen.dart';
import 'package:get/get.dart';
import 'package:flutter_core/helper/services/auth_services.dart';
import 'package:flutter_core/views/ui/auth/lock_screen.dart';
import 'package:flutter_core/views/ui/auth/login_screen.dart';
import 'package:flutter_core/views/ui/auth/reset_password_screen.dart';
import 'package:flutter_core/views/ui/auth/sign_up_screen.dart';
import 'package:flutter_core/views/ui/calendar_screen.dart';
import 'package:flutter_core/views/ui/chat_screen.dart';
import 'package:flutter_core/views/ui/utilities/error_404_screen.dart';
import 'package:flutter_core/views/ui/utilities/error_500_screen.dart';

class AuthMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    return AuthService.isLoggedIn
        ? null
        : const RouteSettings(name: '/auth/login');
  }
}

List<GetPage> getPageRoute() {
  var routes = [
    GetPage(name: '/auth/login', page: () => LoginScreen()),
    GetPage(name: '/auth/sign_up', page: () => SignUpScreen()),
    GetPage(name: '/auth/recover_password', page: () => ResetPasswordScreen()),
    GetPage(name: '/auth/lock', page: () => LockScreen()),

    GetPage(name: '/dashboard', page: () => DashboardScreen()),
    GetPage(name: '/customers', page: () => const CustomersScreen()),
    GetPage(name: '/settings', page: () => const AiConfigScreen()),
    GetPage(name: '/zalo', page: () => const ZaloScreen()),
    GetPage(name: '/chat', page: () => ChatScreen()),

    GetPage(
      name: '/utilities/page-404',
      page: () => Error404Screen(),
      middlewares: [AuthMiddleware()],
    ),
    GetPage(
      name: '/utilities/page-500',
      page: () => Error500Screen(),
      middlewares: [AuthMiddleware()],
    ),
    GetPage(name: '/app/calendar', page: () => CalendarScreen()),
  ];
  return routes
      .map(
        (e) => GetPage(
          name: e.name,
          page: e.page,
          middlewares: e.middlewares,
          transition: Transition.noTransition,
        ),
      )
      .toList();
}
