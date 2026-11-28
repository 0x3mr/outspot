class SupabaseConfig {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const previewEnabled = bool.fromEnvironment('OUTSPOT_PREVIEW');
  static const authRedirectUrl = 'com.example.outspot://login-callback';

  static bool get isPreviewMode =>
      previewEnabled && url.isEmpty && publishableKey.isEmpty;

  static String? get configurationError {
    if (isPreviewMode) return null;
    if (url.isEmpty && publishableKey.isEmpty) {
      return 'Supabase is not configured. Add SUPABASE_URL and '
          'SUPABASE_PUBLISHABLE_KEY, or run with OUTSPOT_PREVIEW=true '
          'to use local sample data.';
    }
    final parsedUrl = Uri.tryParse(url);
    if (parsedUrl == null ||
        parsedUrl.scheme != 'https' ||
        parsedUrl.host.isEmpty) {
      return 'SUPABASE_URL must be a valid HTTPS project URL.';
    }
    if (publishableKey.isEmpty) {
      return 'SUPABASE_PUBLISHABLE_KEY is missing.';
    }
    return null;
  }

  static bool get isConfigured => !isPreviewMode && configurationError == null;
}
