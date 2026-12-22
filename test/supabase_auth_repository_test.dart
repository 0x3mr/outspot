import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/data/repositories/auth_repository.dart';
import 'package:outspot/data/repositories/supabase_auth_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'registration checks the literal username before contacting Auth',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final requests = <Uri>[];
      server.listen((request) async {
        requests.add(request.uri);
        await request.drain<void>();
        request.response.headers.contentType = ContentType.json;
        request.response.write(
          jsonEncode([
            {'id': 'taken'},
          ]),
        );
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
      final repository = SupabaseAuthRepository(client);
      await expectLater(
        repository.signUp(
          displayName: 'Maya',
          username: ' Maya_H_1 ',
          email: 'maya@example.org',
          password: 'fixture',
        ),
        throwsA(isA<UsernameTakenException>()),
      );
      expect(requests.single.path, '/rest/v1/profiles');
      expect(requests.single.queryParameters['username'], r'ilike.Maya\_H\_1');
    },
  );

  test('avatars stay inside the signed-in user\'s storage folder', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final requests = <(String, String, String)>[];
    server.listen((request) async {
      final body = await latin1.decoder.bind(request).join();
      requests.add((request.method, request.uri.path, body));
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        request.method == 'DELETE' ? '[]' : jsonEncode({'Key': 'k', 'Id': 'i'}),
      );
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
    final repository = SupabaseAuthRepository(client);
    final bytes = Uint8List.fromList([1, 2, 3]);

    await expectLater(
      repository.uploadAvatar(bytes: bytes, fileName: 'me.png'),
      throwsStateError,
      reason: 'guests cannot upload',
    );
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
    await expectLater(
      repository.uploadAvatar(
        bytes: Uint8List(5 * 1024 * 1024 + 1),
        fileName: 'big.jpg',
      ),
      throwsStateError,
      reason: 'the bucket accepts at most 5 MB',
    );
    expect(requests, isEmpty);

    final url = await repository.uploadAvatar(bytes: bytes, fileName: 'me.PNG');
    expect(
      url,
      matches(
        RegExp(
          r'/storage/v1/object/public/avatars/user-1/[A-Za-z0-9_-]+\.png$',
        ),
      ),
    );
    expect(
      requests.single.$2,
      startsWith('/storage/v1/object/avatars/user-1/'),
    );

    requests.clear();
    await repository.deleteAvatar(url.replaceFirst('user-1', 'user-2'));
    await repository.deleteAvatar('https://elsewhere.test/user-1/a.png');
    expect(requests, isEmpty, reason: 'only the user\'s own files are removed');
    await repository.deleteAvatar(url);
    expect(requests.single.$1, 'DELETE');
    expect(requests.single.$3, contains('user-1/${url.split('/').last}'));
  });
}
