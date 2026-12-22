import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/app_loading_indicator.dart';
import '../../core/widgets/app_state_widgets.dart';
import '../../data/repositories/spot_repository.dart';
import '../../features/auth/screens/auth_entry_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/create_spot/screens/create_spot_details_screen.dart';
import '../../features/create_spot/screens/create_spot_location_screen.dart';
import '../../features/create_spot/screens/create_spot_review_screen.dart';
import '../../features/navigation/main_navigation_shell.dart';
import '../../features/profile/screens/edit_profile_screen.dart';
import '../../features/profile/screens/liked_screen.dart';
import '../../features/shared/feature_placeholder_screen.dart';
import '../../features/spot_detail/widgets/spot_detail_view.dart';
import '../../models/profile.dart';
import '../../models/spot.dart';
import 'protected_route.dart';
import 'app_routes.dart';

class AppRouter {
  AppRouter._();

  static Route<void> onGenerateRoute(RouteSettings settings) {
    final Widget page = switch (settings.name) {
      AppRoutes.login => const AuthEntryScreen(),
      AppRoutes.signIn => const RegisterScreen(isRegistering: false),
      AppRoutes.register => const RegisterScreen(),
      AppRoutes.feed => const MainNavigationShell(),
      AppRoutes.explore => const MainNavigationShell(initialIndex: 1),
      AppRoutes.createSpot => const ProtectedRoute(
        child: CreateSpotLocationScreen(),
      ),
      AppRoutes.createSpotDetails => const ProtectedRoute(
        child: CreateSpotDetailsScreen(),
      ),
      AppRoutes.createSpotReview
          when settings.arguments is CreateSpotReviewArgs =>
        ProtectedRoute(
          child: CreateSpotReviewScreen(
            args: settings.arguments! as CreateSpotReviewArgs,
          ),
        ),
      AppRoutes.saved => const MainNavigationShell(initialIndex: 2),
      AppRoutes.liked => const ProtectedRoute(child: LikedScreen()),
      AppRoutes.profile => const MainNavigationShell(initialIndex: 3),
      AppRoutes.editProfile when settings.arguments is Profile =>
        ProtectedRoute(
          child: EditProfileScreen(profile: settings.arguments! as Profile),
        ),
      AppRoutes.spotDetail when settings.arguments is Spot => SpotDetailPage(
        spot: settings.arguments! as Spot,
      ),
      AppRoutes.spotDetail when settings.arguments is String => SpotDetailPage(
        spotId: settings.arguments! as String,
      ),
      AppRoutes.spotDetail => const FeaturePlaceholderScreen(
        title: 'Spot not found',
        message: 'Return to the feed and choose a spot to view its details.',
      ),
      _ => const FeaturePlaceholderScreen(
        title: 'Page not found',
        message: 'This page is not available.',
      ),
    };

    return MaterialPageRoute<void>(settings: settings, builder: (_) => page);
  }
}

class SpotDetailPage extends StatefulWidget {
  const SpotDetailPage({super.key, this.spot, this.spotId})
    : assert(spot != null || spotId != null);

  final Spot? spot;
  final String? spotId;

  @override
  State<SpotDetailPage> createState() => _SpotDetailPageState();
}

class _SpotDetailPageState extends State<SpotDetailPage> {
  Spot? _spot;
  bool _isLoading = false;
  bool _isMissing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _spot = widget.spot;
    if (_spot == null && widget.spotId != null) {
      _isLoading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadSpotById();
      });
    }
  }

  Future<void> _loadSpotById() async {
    final id = widget.spotId;
    if (id == null) return;
    SpotRepository? repo;
    try {
      repo = context.read<SpotRepository>();
    } catch (_) {
      repo = null;
    }
    if (repo == null) {
      setState(() {
        _isLoading = false;
        _isMissing = true;
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
      _isMissing = false;
    });
    try {
      final fetched = await repo.getSpot(id);
      if (!mounted) return;
      setState(() {
        _spot = fetched;
        _isMissing = fetched == null;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load this spot.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final spot = _spot;
    return Scaffold(
      appBar: AppBar(title: Text(spot?.placeName ?? 'Spot details')),
      body: _isLoading
          ? const AppLoadingIndicator(label: 'Loading spot')
          : _error != null
          ? AppErrorState(message: _error!, onRetry: _loadSpotById)
          : _isMissing || spot == null
          ? const AppEmptyState(
              title: 'Spot not found',
              message: 'This spot may have been deleted.',
              icon: Icons.place_outlined,
            )
          : SpotDetailView(spot: spot),
    );
  }
}
