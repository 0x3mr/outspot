import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/navigation/app_router.dart';
import '../core/navigation/app_routes.dart';
import '../core/theme/app_theme.dart';
import '../data/repositories/auth_provider.dart';

class OutspotApp extends StatelessWidget {
  const OutspotApp({super.key});

  @override
  Widget build(BuildContext context) {
    final initialRoute = context.read<AuthProvider>().hasSession
        ? AppRoutes.feed
        : AppRoutes.login;
    return MaterialApp(
      title: 'Outspot',
      theme: AppTheme.light,
      initialRoute: initialRoute,
      onGenerateInitialRoutes: (initialRoute) => [
        AppRouter.onGenerateRoute(RouteSettings(name: initialRoute)),
      ],
      onGenerateRoute: AppRouter.onGenerateRoute,
    );
  }
}
