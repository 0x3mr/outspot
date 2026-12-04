import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/data/repositories/supabase_spot_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Runs the repository against a local fake PostgREST server. A delete that
/// row-level security blocks answers 200 with no rows, like the real API.
void main() {
  late HttpServer server;
  late List<Object> deletedRows;
  late SupabaseClient client;
  late SupabaseSpotRepository repository;

  setUp(() async {
    deletedRows = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      await request.drain<void>();
      final body = request.method == 'DELETE' ? deletedRows : const [];
      request.response
        ..statusCode = 200
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(body));
      await request.response.close();
    });
    client = SupabaseClient(
      'http://${server.address.host}:${server.port}',
      'test-publishable-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    repository = SupabaseSpotRepository(client);
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  test('deleteSpot fails when no row was deleted', () async {
    await expectLater(repository.deleteSpot('spot-1'), throwsStateError);
  });

  test('deleteSpot succeeds when the row was deleted', () async {
    deletedRows = [
      {'id': 'spot-1'},
    ];
    await expectLater(repository.deleteSpot('spot-1'), completes);
  });

  test('deleteComment fails when no row was deleted', () async {
    await expectLater(repository.deleteComment('comment-1'), throwsStateError);
  });

  test('deleteComment succeeds when the row was deleted', () async {
    deletedRows = [
      {'id': 'comment-1'},
    ];
    await expectLater(repository.deleteComment('comment-1'), completes);
  });
}
