import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/core/config/supabase_config.dart';

void main() {
  test('missing credentials produce a readable setup message', () {
    expect(SupabaseConfig.isConfigured, isFalse);
    expect(SupabaseConfig.configurationError, contains('SUPABASE_URL'));
    expect(SupabaseConfig.configurationError, contains('OUTSPOT_PREVIEW=true'));
  });
}
