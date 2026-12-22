import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/outspot_app.dart';
import 'app/startup_error_app.dart';
import 'core/config/supabase_config.dart';
import 'data/preferences/filter_preferences.dart';
import 'data/repositories/auth_provider.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/mock_auth_repository.dart';
import 'data/repositories/mock_spot_repository.dart';
import 'data/repositories/spot_provider.dart';
import 'data/repositories/spot_repository.dart';
import 'data/repositories/supabase_auth_repository.dart';
import 'data/repositories/supabase_spot_repository.dart';
import 'models/spot_filter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final configError = SupabaseConfig.configurationError;
  if (configError != null) {
    runApp(StartupErrorApp(message: configError));
    return;
  }

  final isSupabaseConfigured = SupabaseConfig.isConfigured;
  if (isSupabaseConfigured) {
    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        publishableKey: SupabaseConfig.publishableKey,
      );
    } catch (_) {
      runApp(
        const StartupErrorApp(
          message:
              'Supabase could not start. Check the project URL and publishable key.',
        ),
      );
      return;
    }
  }
  final client = isSupabaseConfigured ? Supabase.instance.client : null;
  final AuthRepository authRepository = client == null
      ? MockAuthRepository()
      : SupabaseAuthRepository(client);
  final SpotRepository spotRepository = client == null
      ? MockSpotRepository()
      : SupabaseSpotRepository(client);

  FilterPreferences? preferences;
  var lastFilter = SpotFilter.none;
  try {
    preferences = FilterPreferences(await SharedPreferences.getInstance());
    lastFilter = preferences.load();
  } catch (_) {
    // The app still works without the remembered filter.
  }

  runApp(
    MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: authRepository),
        ChangeNotifierProvider(create: (_) => AuthProvider(authRepository)),
        Provider<SpotRepository>.value(value: spotRepository),
        ChangeNotifierProvider(
          create: (_) => SpotProvider(
            spotRepository,
            filter: lastFilter,
            onFilterChanged: preferences?.save,
          ),
        ),
      ],
      child: const OutspotApp(),
    ),
  );
}
