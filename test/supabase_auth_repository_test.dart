import 'dart:convert';
import 'dart:io';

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
}
