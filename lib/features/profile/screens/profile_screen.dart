import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/navigation/app_routes.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../data/fixtures/sample_data.dart';
import '../../../data/repositories/auth_provider.dart';
import '../../../data/repositories/auth_error_messages.dart';
import '../../../data/repositories/spot_provider.dart';
import '../../../models/profile.dart';
import '../../navigation/main_navigation_shell.dart';
import '../widgets/profile_view.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<SpotProvider>();
      if (provider.spots.isEmpty && !provider.isLoading) provider.loadSpots();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SpotProvider>();
    final auth = context.watch<AuthProvider>();
    final canEditProfile = auth.canPerformProtectedActions;
    if (auth.hasSession && auth.profile == null) {
      return Scaffold(
        body: auth.isLoading
            ? const Center(child: CircularProgressIndicator())
            : AppErrorState(
                message:
                    auth.error ??
                    'Your profile could not be loaded. Try again.',
                onRetry: auth.loadCurrentProfile,
              ),
      );
    }
    final profile = auth.profile ?? sampleProfile;
    return ProfileView(
      profile: profile,
      spots: [
        for (final spot in provider.spots)
          if (spot.author.id == profile.id) spot,
      ],
      isLoadingSpots: provider.isLoading,
      onEditProfile: canEditProfile ? _editProfile : null,
      onSignOut: auth.hasSession ? _signOut : null,
      onOpenSpot: (spot) =>
          Navigator.pushNamed(context, AppRoutes.spotDetail, arguments: spot),
      onCreateSpot: () => Navigator.pushNamed(context, AppRoutes.createSpot),
      onOpenSaved: _openSaved,
    );
  }

  void _openSaved() {
    if (MainNavigationShell.selectTab(
      context,
      MainNavigationShell.savedTabIndex,
    )) {
      return;
    }
    Navigator.pushNamed(context, AppRoutes.saved);
  }

  Future<void> _editProfile() async {
    final result = await Navigator.pushNamed(
      context,
      AppRoutes.editProfile,
      arguments: context.read<AuthProvider>().profile ?? sampleProfile,
    );
    if (!mounted || result is! Profile) return;
    try {
      await context.read<AuthProvider>().updateProfile(result);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Could not update profile. ${AuthErrorMessages.forError(error)}',
            ),
          ),
        );
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Profile updated')));
  }

  Future<void> _signOut() async {
    try {
      await context.read<AuthProvider>().signOut();
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.login, (_) => false);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Could not sign out. ${AuthErrorMessages.forError(error)}',
            ),
          ),
        );
    }
  }
}
