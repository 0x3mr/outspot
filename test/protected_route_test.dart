import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/core/navigation/protected_route.dart';
import 'package:outspot/data/repositories/auth_provider.dart';
import 'package:outspot/data/repositories/mock_auth_repository.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('preview mode can enter the preview create flow', (tester) async {
    await tester.pumpWidget(_app(MockAuthRepository()));

    expect(find.text('Create form'), findsOneWidget);
  });

  testWidgets('live signed-out users are blocked from protected screens', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_LiveAuthRepository()));

    expect(find.text('Sign in to continue'), findsOneWidget);
    expect(find.text('Create form'), findsNothing);
  });
}

Widget _app(MockAuthRepository repository) => ChangeNotifierProvider(
  create: (_) => AuthProvider(repository),
  child: const MaterialApp(
    home: ProtectedRoute(child: Scaffold(body: Text('Create form'))),
  ),
);

class _LiveAuthRepository extends MockAuthRepository {
  @override
  bool get requiresAuthentication => true;
}
