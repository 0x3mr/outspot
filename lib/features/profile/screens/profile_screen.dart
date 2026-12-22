import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/navigation/app_routes.dart';
import '../../../core/widgets/app_state_widgets.dart';
import '../../../data/fixtures/sample_data.dart';
import '../../../data/repositories/auth_provider.dart';
import '../../../data/repositories/auth_error_messages.dart';
import '../../../data/repositories/spot_provider.dart';
import '../../../data/repositories/spot_repository.dart';
import '../../../models/profile.dart';
import '../../../models/spot.dart';
import '../../navigation/main_navigation_shell.dart';
import '../widgets/profile_view.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // The profile loads its own spots: the feed list is paginated and follows
  // the search filter, so it can miss the user's older or filtered-out posts.
  List<Spot> _spots = const [];
  bool _isLoadingSpots = false;
  String? _spotsError;
  String? _loadedProfileId;
  int? _loadedRevision;
  int _request = 0;

  @override
  Widget build(BuildContext context) {
    final postsRevision = context.select<SpotProvider, int>(
      (provider) => provider.postsRevision,
    );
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
    if (profile.id != _loadedProfileId || postsRevision != _loadedRevision) {
      _loadSpots(profile.id, postsRevision);
    }
    return ProfileView(
      profile: profile,
      spots: _spots,
      isLoadingSpots: _isLoadingSpots,
      spotsError: _spotsError,
      onRetrySpots: () => _loadSpots(profile.id, postsRevision, notify: true),
      onEditProfile: canEditProfile ? _editProfile : null,
      onSignOut: auth.hasSession ? _signOut : null,
      onOpenSpot: (spot) =>
          Navigator.pushNamed(context, AppRoutes.spotDetail, arguments: spot),
      onCreateSpot: () => Navigator.pushNamed(context, AppRoutes.createSpot),
      onOpenSaved: _openSaved,
      onOpenLiked: () => Navigator.pushNamed(context, AppRoutes.liked),
    );
  }

  /// Starts loading [profileId]'s spots. From build the state is updated in
  /// place; elsewhere pass [notify] to rebuild.
  void _loadSpots(String profileId, int revision, {bool notify = false}) {
    if (profileId != _loadedProfileId) _spots = const [];
    _loadedProfileId = profileId;
    _loadedRevision = revision;
    void start() {
      _isLoadingSpots = true;
      _spotsError = null;
    }

    notify ? setState(start) : start();
    final request = ++_request;
    Provider.of<SpotRepository>(context, listen: false)
        .listSpotsByAuthor(profileId)
        .then(
          (spots) {
            if (!mounted || request != _request) return;
            setState(() {
              _spots = spots;
              _isLoadingSpots = false;
            });
          },
          onError: (Object _) {
            if (!mounted || request != _request) return;
            setState(() {
              _isLoadingSpots = false;
              _spotsError = 'Could not load your spots. Please try again.';
            });
          },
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
    // EditProfileScreen pops a Profile only after it has been saved.
    if (!mounted || result is! Profile) return;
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
