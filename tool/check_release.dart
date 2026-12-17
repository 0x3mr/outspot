import 'dart:convert';
import 'dart:io';

/// Check the exact file passed to --dart-define-from-file before compiling.
bool validReleaseConfig(Object? config, String projectRef) {
  if (config is! Map || config.length != 2) return false;
  final key = config['SUPABASE_PUBLISHABLE_KEY'];
  return RegExp(r'^[a-z0-9]+$').hasMatch(projectRef) &&
      config['SUPABASE_URL'] == 'https://$projectRef.supabase.co' &&
      key is String &&
      RegExp(r'^sb_publishable_[A-Za-z0-9_-]+$').hasMatch(key);
}

void main(List<String> args) {
  if (args.length == 1) {
    try {
      final config = jsonDecode(
        File('supabase_config.json').readAsStringSync(),
      );
      if (validReleaseConfig(config, args.single)) return;
    } on FileSystemException {
      // Use a generic error so configuration data never reaches logs.
    } on FormatException {
      // Do not print malformed JSON.
    }
  }
  stderr.writeln(
    'Expected a project ref and a matching supabase_config.json '
    'with only the project URL and publishable key.',
  );
  exitCode = 1;
}
