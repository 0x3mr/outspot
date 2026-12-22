import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/data/fixtures/sample_data.dart';
import 'package:outspot/data/repositories/supabase_spot_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Runs the repository against a local fake PostgREST server. A delete that
/// row-level security blocks answers 200 with no rows, like the real API.
void main() {
  late HttpServer server;
  late List<Object> deletedRows;
  late List<Uri> requests;
  late List<Map<String, dynamic>> writes;
  late List<String?> preferences;
  late SupabaseClient client;
  late SupabaseSpotRepository repository;

  setUp(() async {
    deletedRows = [];
    requests = [];
    writes = [];
    preferences = [];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      requests.add(request.uri);
      final input = await utf8.decoder.bind(request).join();
      Object body = request.method == 'DELETE' ? deletedRows : const [];
      if (request.method == 'POST') {
        writes.add(jsonDecode(input) as Map<String, dynamic>);
        preferences.add(request.headers.value('prefer'));
        // A retried POST with ignore-duplicates returns no new rows.
      } else if (request.uri.queryParameters.containsKey('request_key')) {
        body = {
          ...writes.last,
          'id': 'existing',
          'created_at': '2026-12-17T00:00:00Z',
          'author': sampleProfile.toMap(),
          'saved_spots': [
            {'spot_id': 'existing'},
          ],
        };
      }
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

  test(
    'guest reads omit private saves and duplicate writes recover the original rows',
    () async {
      await repository.listSpots();
      expect(
        requests.single.queryParameters['select'],
        isNot(contains('saved_spots')),
      );
      await client.auth.setInitialSession(
        jsonEncode({
          'access_token': 'fixture',
          'token_type': 'bearer',
          'user': {
            'id': sampleProfile.id,
            'aud': 'authenticated',
            'created_at': '2026-12-17T00:00:00Z',
          },
        }),
      );
      final spot = await repository.createSpot(sampleSpots.first);
      expect(spot.id, 'existing');
      expect(spot.isSaved, isTrue);
      expect(
        requests.last.queryParameters['select'],
        contains('saved_spots(spot_id)'),
      );
      final comment = await repository.addComment(sampleComments.first);
      expect(comment.id, 'existing');
      expect(requests, hasLength(5));
      for (final i in [0, 1]) {
        final draft = i == 0 ? sampleSpots.first.id : sampleComments.first.id;
        expect(preferences[i], contains('resolution=ignore-duplicates'));
        expect(writes[i]['request_key'], draft);
        expect(
          requests[1 + 2 * i].queryParameters['on_conflict'],
          'author_id,request_key',
        );
        expect(
          requests[2 + 2 * i].queryParameters['author_id'],
          'eq.${sampleProfile.id}',
        );
        expect(requests[2 + 2 * i].queryParameters['request_key'], 'eq.$draft');
      }
    },
  );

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

  test('every list request is bounded', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final requests = <Uri>[];
    server.listen((request) async {
      requests.add(request.uri);
      final rows = request.uri.path.endsWith('/spot_likes')
          ? [
              {
                'spot': {
                  ...sampleSpots.first.toMap(includeIdentity: true),
                  'author': sampleProfile.toMap(),
                  'likes': [
                    {'count': 3},
                  ],
                },
              },
            ]
          : request.uri.path.endsWith('/comments')
          ? [
              for (final hour in [2, 1])
                {
                  'id': 'c$hour',
                  'spot_id': 's',
                  'text': 'hi',
                  'created_at': '2026-12-17T0$hour:00:00Z',
                  'author': sampleProfile.toMap(),
                },
            ]
          : const <Object>[];
      request.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(rows));
      await request.response.close();
    });
    final client = SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'fixture',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(() async {
      await client.dispose();
      await server.close(force: true);
    });
    await client.auth.setInitialSession(
      jsonEncode({
        'access_token': 'fixture',
        'token_type': 'bearer',
        'user': {
          'id': 'user-1',
          'aud': 'authenticated',
          'created_at': '2026-12-17T00:00:00Z',
        },
      }),
    );
    final repository = SupabaseSpotRepository(client);
    await repository.listSpots();
    await repository.listSpotsByAuthor('user-1');
    await repository.listSavedSpots();
    final comments = await repository.listComments('s');
    expect(await repository.listLikedSpots(), hasLength(1));

    expect(requests.map((uri) => uri.queryParameters['limit']), [
      '20',
      '100',
      '100',
      '100',
      '100',
    ]);
    final liked = requests[4].queryParameters;
    expect(liked['select'], startsWith('spot:spots!inner('));
    expect(liked['user_id'], 'eq.user-1');
    expect(liked['order'], startsWith('created_at.desc'));
    final saved = requests[2].queryParameters;
    expect(saved['select'], contains('saved_spots!inner(spot_id)'));
    expect(saved['saved_spots.user_id'], 'eq.user-1');
    // The latest comments are fetched, then shown oldest first.
    expect(requests[3].queryParameters['order'], startsWith('created_at.desc'));
    expect(comments.map((comment) => comment.id), ['c1', 'c2']);
  });
}
