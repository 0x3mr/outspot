import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/core/config/supabase_config.dart';

import '../tool/check_release.dart' as release;

void main() {
  test('missing credentials produce a readable setup message', () {
    expect(SupabaseConfig.isConfigured, isFalse);
    expect(SupabaseConfig.configurationError, contains('SUPABASE_URL'));
    expect(SupabaseConfig.configurationError, contains('OUTSPOT_PREVIEW=true'));
  });

  test(
    'release preflight requires the intended project and public defines only',
    () {
      const config = {
        'SUPABASE_URL': 'https://fixture.supabase.co',
        'SUPABASE_PUBLISHABLE_KEY': 'sb_publishable_fixture',
      };
      expect(release.validReleaseConfig(config, 'fixture'), isTrue);
      expect(release.validReleaseConfig(config, 'other'), isFalse);
      for (final invalid in [
        {...config, 'OUTSPOT_PREVIEW': true},
        {...config, 'SUPABASE_PUBLISHABLE_KEY': 'sb_secret_fixture'},
        {...config, 'SUPABASE_PUBLISHABLE_KEY': 'eyJ.invalid'},
      ]) {
        expect(release.validReleaseConfig(invalid, 'fixture'), isFalse);
      }
    },
  );
}
