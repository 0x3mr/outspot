import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:outspot/core/navigation/app_routes.dart';
import 'package:outspot/core/theme/app_theme.dart';
import 'package:outspot/data/fixtures/sample_data.dart';
import 'package:outspot/data/repositories/auth_provider.dart';
import 'package:outspot/data/repositories/auth_repository.dart';
import 'package:outspot/data/repositories/mock_auth_repository.dart';
import 'package:outspot/data/repositories/mock_spot_repository.dart';
import 'package:outspot/data/repositories/spot_provider.dart';
import 'package:outspot/data/repositories/spot_repository.dart';
import 'package:outspot/features/auth/screens/register_screen.dart';
import 'package:outspot/features/create_spot/screens/create_spot_details_screen.dart';
import 'package:outspot/features/navigation/main_navigation_shell.dart';
import 'package:outspot/features/profile/screens/edit_profile_screen.dart';
import 'package:outspot/features/saved/screens/saved_screen.dart';
import 'package:outspot/features/spot_detail/widgets/spot_detail_view.dart';
import 'package:outspot/models/profile.dart';
import 'package:outspot/models/spot.dart';
import 'package:provider/provider.dart';

void main() {
  for (final size in [const Size(320, 568), const Size(430, 932)]) {
    group('Phone ${size.width} with large text', () {
      late MockAuthRepository auth;
      late MockSpotRepository repo;

      Future<void> show(WidgetTester tester, Widget screen) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        auth = MockAuthRepository();
        repo = MockSpotRepository(savedSpotIds: {});
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<AuthRepository>.value(value: auth),
              ChangeNotifierProvider(create: (_) => AuthProvider(auth)),
              Provider<SpotRepository>.value(value: repo),
              ChangeNotifierProvider(create: (_) => SpotProvider(repo)),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(1.6)),
                child: child!,
              ),
              onGenerateInitialRoutes: (_) => [
                MaterialPageRoute<void>(builder: (_) => screen),
              ],
              routes: {
                AppRoutes.feed: (_) => const Scaffold(body: Text('Signed in')),
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<void> reveal(WidgetTester tester, Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        expect(target.hitTestable(), findsOneWidget);
        expect(
          tester.getBottomLeft(target).dy,
          lessThanOrEqualTo(size.height - tester.view.viewInsets.bottom + 1),
        );
      }

      Future<void> enter(
        WidgetTester tester,
        String label,
        String value,
      ) async {
        final field = find.widgetWithText(TextFormField, label);
        await tester.ensureVisible(field);
        await tester.enterText(field, value);
        tester.view.viewInsets = const FakeViewPadding(bottom: 220);
        await tester.pumpAndSettle();
        await reveal(tester, field);
      }

      testWidgets('search and saved tab stay usable above the keyboard', (
        tester,
      ) async {
        await show(tester, const MainNavigationShell());
        expect(find.text('Sample Cafe'), findsOneWidget);
        expect(find.byTooltip('Create a spot'), findsOneWidget);
        final filters = find.byTooltip('Filters');
        expect(tester.getSize(filters).shortestSide, greaterThanOrEqualTo(48));
        final search = find.byType(TextField);
        await tester.enterText(search, 'no results');
        tester.view.viewInsets = const FakeViewPadding(bottom: 220);
        await tester.pumpAndSettle();
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        expect(find.text('No matching spots'), findsOneWidget);
        await tester.tap(find.text('Saved'));
        await tester.pumpAndSettle();
        expect(find.text('Your saved spots live here'), findsOneWidget);
        expect(tester.testTextInput.isVisible, isFalse);
      });

      for (final register in [true, false]) {
        testWidgets(
          'auth form submits with keyboard open, register=$register',
          (tester) async {
            await show(tester, RegisterScreen(isRegistering: register));
            final submit = find.widgetWithText(
              FilledButton,
              register ? 'Create account' : 'Sign in',
            );
            if (register) {
              await reveal(tester, submit);
              await tester.tap(submit);
              await tester.pumpAndSettle();
              expect(
                find.text('Enter your name').hitTestable(),
                findsOneWidget,
              );
              await enter(tester, 'Name', 'Maya');
              await enter(tester, 'Username', 'maya_123');
            }
            await enter(tester, 'Email', 'maya@example.org');
            await enter(tester, 'Password', 'fixture123');
            if (register) await enter(tester, 'Confirm password', 'fixture123');
            await reveal(tester, submit);
            await tester.tap(submit);
            await tester.pump(RegisterScreen.mockSubmitDelay);
            await tester.pumpAndSettle();
            expect(find.text('Signed in'), findsOneWidget);
          },
        );
      }

      testWidgets('profile edits are reachable with keyboard open', (
        tester,
      ) async {
        await show(tester, EditProfileScreen(profile: sampleProfile));
        await enter(tester, 'Display name', 'New name');
        await enter(tester, 'Bio', 'Quiet places');
        final save = find.text('Save changes');
        await reveal(tester, save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect((await auth.currentProfile())?.bio, 'Quiet places');
      });

      testWidgets('caption can be edited and missing photo is explained', (
        tester,
      ) async {
        await show(tester, const CreateSpotDetailsScreen());
        await enter(tester, 'Place name (optional)', 'Nile');
        await enter(tester, 'Caption', 'Caption ' * 30);
        final submit = find.text('Preview spot');
        await reveal(tester, submit);
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(find.text('Please add a photo of your spot.'), findsOneWidget);
      });

      testWidgets('long author, caption and comments wrap and send', (
        tester,
      ) async {
        final spot = Spot(
          id: 'long',
          author: Profile(
            id: 'a',
            username: 'x' * 20,
            displayName: 'Long name ' * 10,
          ),
          caption: 'A' * 280,
          createdAt: DateTime.utc(2026),
        );
        await show(tester, Scaffold(body: SpotDetailView(spot: spot)));
        expect(find.text(spot.caption), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byTooltip('Post comment'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(find.byType(TextField), 'Useful!');
        tester.view.viewInsets = const FakeViewPadding(bottom: 220);
        await tester.pumpAndSettle();
        final send = find.byTooltip('Post comment');
        await reveal(tester, send);
        await tester.tap(send);
        await tester.pumpAndSettle();
        expect((await repo.listComments(spot.id)).single.text, 'Useful!');
      });

      testWidgets('Saved empty message can scroll on a short screen', (
        tester,
      ) async {
        await show(tester, const Scaffold(body: SavedScreen()));
        tester.view.viewInsets = const FakeViewPadding(bottom: 220);
        await tester.pumpAndSettle();
        await reveal(tester, find.textContaining('only visible to you'));
      });
    });
  }
}
