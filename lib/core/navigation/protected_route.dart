import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/auth_provider.dart';
import '../widgets/app_state_widgets.dart';
import 'app_routes.dart';

class ProtectedRoute extends StatelessWidget {
  const ProtectedRoute({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.watch<AuthProvider>().canPerformProtectedActions) return child;
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in required')),
      body: AppEmptyState(
        title: 'Sign in to continue',
        message: 'Create an account or sign in before making changes.',
        icon: Icons.lock_outline_rounded,
        actionLabel: 'Sign in',
        onAction: () => Navigator.pushNamed(context, AppRoutes.signIn),
      ),
    );
  }
}
