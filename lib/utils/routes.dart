import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../views/screen_controller.dart';
import '../views/common/login/login_screen.dart';
import '../views/splash_screen.dart';

import '../views/dealer_dashboard/dealer_dashboard_page.dart';

class Routes {
  static const String flash = '/';
  static const String login = '/login';
  static const String loginOtp = '/login';
  static const String dashboard = '/dashboard';
  static const String dealerDashboard = '/dealerDashboard';

  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case Routes.flash:
        return MaterialPageRoute(
          builder: (_) => const SplashScreen(),
          settings: settings,
        );
      case Routes.login:
      case Routes.loginOtp:
        return MaterialPageRoute(
          builder: (_) => const LoginScreen(),
          settings: settings,
        );
      case Routes.dashboard:
        return MaterialPageRoute(
          builder: (_) => const ScreenController(),
          settings: settings,
        );
      case Routes.dealerDashboard:
        return MaterialPageRoute(
          builder: (_) => const DealerDashboardPage(),
          settings: settings,
        );
      default:
        return MaterialPageRoute(
          builder: (_) => const LoginScreen(),
          settings: settings,
        );
    }
  }
}