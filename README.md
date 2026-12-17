# Outspot

Outspot is a Flutter mobile application for discovering and sharing places.

## Requirements

- Flutter SDK
- Android Studio
- Android SDK and an Android emulator or compatible Android device

## Supported Platforms

- Android

## Android Package Identifier

See the `applicationId` in `android/app/build.gradle` or `android/app/build.gradle.kts`.

## Setup

From the repository root:

```bash
flutter pub get
```

## Run

For local UI work without a Supabase project, explicitly enable the sample-data preview:

```bash
flutter run --dart-define=OUTSPOT_PREVIEW=true
```

For the Supabase app, copy `supabase_config.example.json` to the ignored `supabase_config.json`, fill in the project URL and publishable key, then run:

```bash
flutter run --dart-define-from-file=supabase_config.json
```

Without valid configuration or the explicit preview flag, Outspot opens a setup screen with the missing configuration explained.

To target a specific connected device:

```bash
flutter devices
flutter run -d <device-id>
```

## Project Structure

- `lib/main.dart` — application entry point and shared dependency setup.
- `lib/features/navigation/` — persistent main navigation shell.
- `lib/app/outspot_app.dart` — the single `MaterialApp` shell and app-wide theme.
- `lib/core/navigation/app_routes.dart` — central route-name and route-title registry.
- `lib/core/navigation/app_router.dart` — the only named-route factory.
- `lib/core/theme/` — shared color, typography, and spacing tokens.
- `lib/core/widgets/` — reusable buttons, form fields, tags, cards, loading, empty, and error states.
- `lib/models/` — shared `Spot`, `Profile`, and `Comment` models.
- `lib/data/repositories/` — repository contract, mock implementation, and shared spot provider.
- `lib/data/fixtures/` — local sample data used during development and testing.
- `lib/features/auth/` — authentication screens and shared `AuthValidators`.
- `lib/features/feed/` — feed screen and spot-card/list widgets.
- `lib/features/explore/` — explore screen and map-marker preview widget.
- `lib/features/create_spot/` — create-spot screen and behavior.
- `lib/features/profile/` — profile and edit-profile screens, profile view and avatar widgets.
- `lib/features/saved/` — Saved Places screen.
- `lib/features/spot_detail/` — spot-detail screen and widget.
- `lib/features/shared/` — temporary feature placeholders used while screens are built.
- `test/` — automated unit, widget, and application tests.
- `docs/` — project concept and milestone plan (`phase-1-concept.md`) and app screenshots.

`OutspotApp` is the only app shell; register named screens in `AppRoutes` and resolve them in `AppRouter`. Login and registration routes sit outside the main shell. The local preview offers entry into Feed, Explore, Create, Saved, and Profile without a backend session. Create begins at location selection on the map (move the pin or center on the current location), continues to a validated details form with a camera or gallery photo, tags, and a budget, and ends at a review step that uploads the photo and publishes the spot.

The main shell preserves Feed, Explore, Saved, and Profile tab state while switching destinations. Its centered Create action pushes the location-first flow, so Back returns to the prior tab. Spot cards open the matching detail route.

Repository-backed screens should handle loading, empty, error, and data states with `AppLoadingIndicator`, `AppEmptyState`, and `AppErrorState`. Forms should use `AppTextField` validation and `AppSubmitButton` for disabled/submitting feedback. Feed and Saved exercise these states with the mock repository.

Shared controls live in `lib/core/widgets/`: `AppButton`, `AppTextField`, `AppTagChip`, `SpotCardShell`, page padding, and common state widgets. `AppTheme` and `AppSpacing` are the source for shared type, color, and spacing decisions. Feature screens live in their respective `lib/features/<feature>/screens/` folders. Authentication and spot data use Supabase when configured; with the explicit preview flag and no credentials, the app uses in-memory preview repositories.

## Phase 1 Screens

| Welcome | Create account | Feed | Spot detail | Explore |
| --- | --- | --- | --- | --- |
| ![Welcome](docs/screenshots/01-welcome.jpg) | ![Create account validation](docs/screenshots/02-register-validation.jpg) | ![Feed](docs/screenshots/03-feed.jpg) | ![Spot detail](docs/screenshots/04-spot-detail.jpg) | ![Explore map](docs/screenshots/05-explore.jpg) |

| Choose location | Spot details | Saved | Profile | Edit profile |
| --- | --- | --- | --- | --- |
| ![Choose location](docs/screenshots/06-create-location.jpg) | ![Spot details form](docs/screenshots/07-create-details.jpg) | ![Saved places](docs/screenshots/08-saved.jpg) | ![Profile](docs/screenshots/09-profile.jpg) | ![Edit profile](docs/screenshots/10-edit-profile.jpg) |

The screenshots above are from Phase 1; the screens keep the same layout in Phase 2.

### Week 8 demo path

Run against Supabase (`--dart-define-from-file=supabase_config.json`) with two accounts, **A** and **B**, where A has already posted a few spots:

1. Sign in as **B**. The feed loads A's spots newest first; pull to refresh.
2. Type a word from a caption in the search bar, then open **Filters** and pick a tag and a budget. Switch to **Explore**: the map shows the same results. **Clear all**.
3. Tap a marker, open the spot, then like, save, and comment. Open **Saved** to see it there.
4. Tap **+**: center on the current location, move the pin, confirm; take a photo, pick tags and a budget, review, and publish. The spot appears at the top of the feed and as a marker.
5. On **Profile**, the new spot is listed with the post count. Edit the display name and bio, and save.
6. Force-stop and relaunch: the session, the new spot, the like, save, comment, and profile edits are all still there.

### Preview mode

With `OUTSPOT_PREVIEW=true` and no Supabase configuration, the app runs on in-memory data. Accounts, spots, likes, saves, comments, and profile edits work for the session but are lost when the app restarts; photos are not uploaded.

## Supabase setup

1. Install the [Supabase CLI](https://supabase.com/docs/guides/cli) and create a Supabase project.
2. Link this repository to the project and apply the checked-in database migration:

   ```bash
   supabase link --project-ref <project-ref>
   supabase db push
   ```

3. Copy `supabase_config.example.json` to the ignored `supabase_config.json`, then enter the project URL and **publishable** key from the Supabase Connect panel. Run the app with:

   ```bash
   flutter run --dart-define-from-file=supabase_config.json
   ```

The app uses only the client-safe publishable key. Never put a secret or service-role key in Flutter code or build arguments. The migration creates profiles, spots, likes, saves, comments, row-level security policies, and the `spot-images` and `avatars` buckets. It does not create a Supabase project or store project credentials.

The Supabase Free plan currently includes two active projects, 500 MB database size per project, 1 GB file storage, 5 GB egress, and 50,000 monthly active users. Free projects may pause after a week of low activity. These quotas are enough for the course prototype; no paid add-ons are selected. Recheck limits before relying on the service for production because plan terms can change. See [Supabase billing](https://supabase.com/docs/guides/platform/billing-on-supabase), [pricing](https://supabase.com/pricing), and [project pausing](https://supabase.com/docs/guides/platform/free-project-pausing).

Email confirmation is controlled by the Supabase project's Auth settings. The app returns confirmation links to `com.example.outspot://login-callback`. Add that URL to the project's Auth redirect allow list; Android is configured to open it. The application ID and redirect scheme are still the starter project's `com.example.outspot` and should be changed together before release.

### Release configuration check

Compare the project ref and publishable key with the intended project's Connect panel. Run the following from the repository root, substituting that ref. The check rejects extra defines, preview mode, other URLs and non-publishable key formats before compilation. A key's prefix alone cannot confirm project membership. Verify sign-in and a test write on the intended project.

```bash
dart tool/check_release.dart <project-ref> && flutter build apk --release --dart-define-from-file=supabase_config.json
git log --all --name-only --format= -i -G 'service.role|sb_secret_|eyJ[A-Za-z0-9_-]{15}|gh[pousr]_|github_pat_|PRIVATE KEY|(password|token|secret|api_key)\s*[:=]|postgres(ql)?://'
git log --all --name-only --format= | sort -u | grep -Ei '(\.env|\.pem|\.jks|key.properties|supabase_config.*json|keystore)'
```

Review matches privately, including deleted files. If a privileged credential leaks, revoke or rotate it immediately in the issuing service, update server secrets, audit usage, remove it from builds and coordinate history cleanup with maintainers. Never put a replacement in the app. The current release variant uses debug signing for local course testing. Use a dedicated signing key before distribution.

### Database access rules

RLS and column grants apply together. Authenticated writes check the owner against `auth.uid()`. Clients cannot change ownership or creation times.

| Table | Read | Insert | Update | Delete |
| --- | --- | --- | --- | --- |
| profiles | Public | Signup trigger or own missing profile | Own profile fields | No client delete |
| spots | Public | Own | Own content | Own, cascading to likes, saves and comments |
| spot_likes | Public | Own, once per spot | None | Own |
| saved_spots | Owner only | Own, once per spot | None | Own |
| comments | Public | Own | None | Own |

Run `psql -X -v ON_ERROR_STOP=1 -f supabase/tests/access.sql` against an isolated migrated test database as postgres. The transaction creates two temporary identities, switches roles and rolls back.

### Write integrity and storage

Apply `202612170002_retry_keys.sql` after the integrity migration before running this client. Spot and comment submissions use a unique per-author draft key. On an uncertain publish result, retry from the same review screen to reuse the photo and recover the existing row. Leaving that screen or restarting discards the retry key. Check the feed before creating another draft.

Apply `202612170001_write_integrity.sql` after the vocabulary migration with `supabase db push`. Existing rows remain readable. Before validating the new constraints, review older rows with incomplete coordinates, long captions or nonstandard image URLs with their owners. Such rows may require correction before edits.

Both buckets allow public downloads. Only the authenticated user's UUID folder permits metadata reads, uploads, replacements and removal. The database checks URL shape and owner path. It cannot establish that the host belongs to the configured project or that a file exists. The client checks the configured bucket URL before creating a spot or removing a photo. Storage cleanup after deletion or failed publication is best effort. Check for orphan files after interrupted requests.

Run `bash supabase/tests/run_local.sh` with PostgreSQL tools on PATH to test both SQL suites in a temporary, socket-only cluster with simulated Auth and Storage tables. Use `integrity.sql` only in this fixture. It exercises metadata writes directly. On Supabase use the Storage API with two test accounts to confirm public download, owner replacement and removal, and rejection of writes to the other account's path in each bucket.

## Phase 2 Contract

The `Profile`, `Spot`, `Comment`, route names, and `SpotRepository` contract are carried forward from Phase 1. Supabase access stays behind repositories and Provider state; auth and profile screens now call the auth provider for real account actions.

**Models** (`lib/models/`)

| Model | Fields |
| --- | --- |
| `Profile` | `id`, `username`, `displayName?`, `avatarUrl?`, `bio?`, `joinedAt?` |
| `Spot` | `id`, `author` (`Profile`), `caption`, `createdAt`, `placeName?`, `latitude?`, `longitude?`, `photoReference?`, `tags`, `budgetLabel?`, `likeCount?` |
| `Comment` | `id`, `spotId`, `author` (`Profile`), `text`, `createdAt` |

**Repository** (`SpotRepository`): `listSpots` (newest first, keyset pages, optional `SpotFilter`), `listSpotsByAuthor` (all of one user's spots for Profile), `getSpot`, `uploadSpotPhoto`, `deleteSpotPhoto`, `createSpot`, `editSpot`, `deleteSpot` (fails if no row was deleted), `isSpotLiked`, `likeSpot`, `unlikeSpot`, `isSpotSaved`, `saveSpot`, `unsaveSpot`, `listSavedSpots` (newest first), `listComments`, `addComment`, `deleteComment`. `SpotProvider` exposes the loaded feed and filter to widgets; its `savedRevision` and `postsRevision` counters tell Saved and Profile to reload after a change.

**Tags, budgets, and search:** `SpotVocabulary` (`lib/models/spot_vocabulary.dart`) is the only list of tags and budgets. Records store its stable values (`good_for_studying`, `under_100_egp`); the UI shows its labels. Feed and Explore share one search/filter bar backed by `SpotProvider.filter`, so both show the same results. Active filters appear as removable chips with a Clear all action. When nothing matches, both screens show a no-match state with Clear filters, kept separate from the load-error state. A spot matches when it has every selected tag, the selected budget, and the search text in its caption or place name (case-insensitive substring; punctuation is ignored). Filtering runs in the Supabase query, so it covers all records, not just the loaded page. Values saved before the vocabulary that the `202612040001` migration could not map are shown as stored but don't match any filter.

**Routes** (`AppRoutes`)

| Route | Screen | Argument |
| --- | --- | --- |
| `/login` | Welcome (initial route) | — |
| `/sign-in`, `/register` | Auth form | — |
| `/`, `/explore`, `/saved`, `/profile` | Main shell on that tab | — |
| `/create` → `/create/details` → `/create/review` | Create-a-spot flow | `CreateSpotReviewArgs` for review |
| `/spot-detail` | Spot detail | `Spot` |
| `/profile/edit` | Edit profile; saves, then pops the saved `Profile` (stays open with the edits if saving fails) | `Profile` |

**Owner boundaries:** unchanged; see the workstream table below.

## Architecture and Integration Rules

- Register application route names in `lib/core/navigation/app_routes.dart` and resolve them only in `lib/core/navigation/app_router.dart`.
- Keep app-wide dependency setup in `lib/main.dart`, the single app shell in `lib/app/outspot_app.dart`, and feature-specific UI and behavior inside the relevant feature folder.
- Use the shared models in `lib/models/`. Do not define competing feature-specific versions of `Spot`, `Profile`, or `Comment`.
- Features should access spot data through `SpotRepository` and its shared provider rather than implementing their own data access.
- `MockSpotRepository` and local fixtures support preview and widget tests. `SupabaseSpotRepository` implements the same contract so widgets do not depend on the storage implementation.
- Announce planned changes to `pubspec.yaml`, app startup, global routes, shared models, or shared theme in the team channel before editing those shared files. The integration coordinator owns these shared integration points.
- Keep pull requests focused, identify the related issue, describe shared files changed, and include test evidence. Before a UI PR is reviewed, its owner, shared files changed, and test evidence must be visible in the PR.

### Default workstream ownership and handoff

Each workstream has one default owner at a time. The team maps the contributor slots to names on the project board before parallel feature work starts; a PR author is responsible for recording the actual owner and handoff there.

| Workstream | Default owner | Scope and integration point |
| --- | --- | --- |
| Feed and profile | Contributor A | `lib/features/feed/`, `lib/features/profile/`; consume shared models and `SpotRepository`. |
| Explore and spot detail | Contributor B | `lib/features/explore/`, `lib/features/spot_detail/`; consume shared models and `SpotRepository`. |
| Create spot and auth | Contributor C | `lib/features/create_spot/`, `lib/features/auth/`; use shared models and repository contracts. |
| App integration | Integration coordinator | `lib/main.dart`, `lib/app/`, `lib/core/navigation/`, `lib/core/theme/`, `lib/models/`, `lib/data/repositories/`, and `pubspec.yaml`. Announce changes to shared files before editing. |

For handoff, the current owner opens a focused PR with the related task, changed shared files, route/repository integration points, and test evidence. The next owner takes over after review and records the new owner on the project board. Avoid concurrent edits to the integration coordinator's shared files; coordinate those changes in the team channel first.

## Phase 2 Acceptance Checklist

Run on a real Android build against the Supabase project (`--dart-define-from-file=supabase_config.json`), starting from a clean install or cleared app data. Use two accounts, **A** and **B**. Record each case as pass/fail; file every failure with the screen, account, and exact steps.

**Core journey (P2-08.1)**

1. Register A; confirm the email if the project requires it, then sign in. Invalid credentials show a message and no crash.
2. Feed loads newest first; pull to refresh works; **Load more spots** appears only when there are more.
3. Explore shows a marker for every spot with coordinates; tapping a marker opens its preview, then its detail.
4. As A, tap **+**: center on the current location (allow the permission), move the pin, and confirm.
5. Take a photo with the camera, then replace it from the gallery; pick two tags and a budget; preview; publish once.
6. The new spot appears at the top of Feed and as a marker at the chosen point, with its photo, tags, and budget.
7. Filters: pick a tag, then a tag plus a budget, then search a word from the caption; Feed and Explore show the same results. Clear all restores everything; a term with no match shows **No matching spots**.
8. Sign out, register B. B sees A's spot, likes it, saves it, and comments; the like count, Saved list, and comment persist after leaving and reopening the spot.
9. B edits the profile (display name, bio); the change shows on Profile and on B's comments.
10. B cannot edit or delete A's spot. Back as A: edit the spot's caption, tags, and budget, then delete it; it disappears from Feed, Explore, and Saved.
11. Force-stop and relaunch: the session, B's like/save/comment, and profile edits are still there.

**Failure and recovery cases (P2-08.2)**

| Case | Expected |
| --- | --- |
| Deny location permission | Pin stays on the default point; manual placement still works; a message explains it. |
| Cancel camera or gallery | Form fields stay as typed; no photo is attached. |
| Tap **Publish** repeatedly | Exactly one spot is created. |
| No internet on Feed/Explore/Saved/Profile | Error state with **Try again**, not an empty list; retry recovers once online. If the feed already shows spots, they stay and a **Could not update spots** banner offers **Retry**. |
| No internet while publishing | Clear error; no spot or orphaned photo left behind; retry works. |
| No internet while liking/saving/commenting | Error message; the UI does not keep showing an unsaved like, save, or comment. |
| Filters with no match vs. no internet | **No matching spots** vs. **Something went wrong**: two different states. |
| Expired session (sign out on another device or revoke) | The next action asks the user to sign in again; nothing is reported as saved. |
| Empty feed (no spots) | **No spots yet** empty state; pull to refresh still works. |

### Phase 3 regression record (#68)

2026-12-17 · Codex · Outspot 1.0.0+1 · Flutter 3.47.7 on Linux · headless, no release APK. Formatting and analysis passed, 144 tests passed with `flutter test --no-pub --concurrency=1`, and both isolated PostgreSQL suites passed. No live Auth, Storage, GPS, tile delivery or device persistence was exercised.

P3-03 widget checks passed at 320×568 and 430×932 logical pixels with 160% text and simulated keyboard insets. On Android, repeat sign-in, registration, profile editing, caption and comment entry with a real keyboard. Check that the submit controls and validation messages remain reachable.

Use the numbered core journey and recovery cases above on the merged Android release candidate after #70, #71, #72 and #75. Record date, tester, device, version, commit and pass/fail per row. Run restart checks **before** deleting the spot, then verify deletion after another restart. Link any failure to reproduction steps.

| README case | Headless coverage that passed | Android RC |
| --- | --- | --- |
| 1 | Registration validation, rejected sign-in and retry | Pending email confirmation and real session |
| 2 | Feed loading, ordering, refresh and paging | Pending live paging |
| 3 | Marker placement and detail routing | Pending tiles and marker tap |
| 4 | Location timeout and pin validation | Pending GPS and manual pin confirmation |
| 5 | Picker fixture, options, review and double-submit guard | Pending camera, gallery and upload |
| 6 | Created spot and matching marker coordinates | Pending shared photo and data |
| 7 | Combined filters, no match and reset | Pending backend results |
| 8 | Like, save, comment and retry | Pending two accounts and persistence |
| 9 | Profile editing and comment attribution | Pending live propagation |
| 10 | Owner controls, edit, cancel, delete and SQL cascades | Pending live deletion and object cleanup |
| 11 | In-memory state only | Pending force-stop and restart |
| Deny location | Simulated denial, permanent block, disabled services, settings retry and manual drag/confirm | Pending Android settings round trip |
| Cancel picker | Camera denial, gallery fallback and cancelled retake preserve draft | Pending native camera and picker |
| Repeat publish | Single submission and SQL retry keys | Pending live row count |
| Offline screens | Feed, map, Saved and Profile errors, selective tile retry and bookmark sync | Pending actual tile recovery without zoom |
| Offline publish | Cleanup on rejection and reuse of upload after lost response | Pending orphan check |
| Offline interactions | Counts and draft retained, successful retry | Pending network interruption |
| Filters offline | Error distinct from no match | Pending live queries |
| Expired session | Protected screens tested | Pending token expiry and revocation |
| Empty feed | Empty state and pull to refresh | Pending isolated empty project |

## Known Limitations

- **Database migration:** `supabase/migrations/202612040001_spot_vocabulary_values.sql` rewrites old tag and budget labels to vocabulary values. Run `supabase db push` on the shared project before the demo; until then, older spots keep their labels and don't match filters.
- **Profile photo:** **Change photo** on Edit profile still shows a placeholder message; avatar uploads are not implemented yet (the `avatars` bucket exists).
- **Expired sessions:** a revoked session (for example, signed out on another device) keeps working until its access token expires, up to an hour. When the refresh then fails, the app signs out: the current screen stays open, the next action that needs an account opens **Sign in**, and a relaunch starts signed out. Nothing is reported as saved.
- **Like counts** on feed cards refresh with the feed; another user's new likes appear after a pull to refresh.
- **Release identity:** the application ID and auth redirect scheme are still `com.example.outspot`.
- **Hosting:** a Supabase Free project pauses after a week of low activity; open the dashboard to resume it before a demo.

## Quality Checks

Run before opening a pull request:

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```
