# Outspot

Outspot is a Flutter app for discovering and sharing places worth visiting. People browse a photo feed or a map, filter by tag and budget, and publish their own spots with a location and a photo.

<img src="docs/screenshots/03-feed.jpg" width="240" alt="Feed"> <img src="docs/screenshots/05-explore.jpg" width="240" alt="Explore map"> <img src="docs/screenshots/04-spot-detail.jpg" width="240" alt="Spot detail">

More screens are in the [final report](docs/final-report.md).

| Document | Contents |
| --- | --- |
| [Final report](docs/final-report.md) | Purpose, features by phase, stack, data and security, tests, limitations |
| [Demo script](docs/demo.md) | Preparation, the walkthrough and what to do if something fails |
| [Acceptance checklist](docs/acceptance-checklist.md) | Manual test cases and recorded results |
| [Phase 1 concept](docs/phase-1-concept.md) | Original idea and milestone plan |

## Features

- Email registration, sign-in, sign-out and session restore
- Newest-first feed with paging, pull to refresh, search, and tag and budget filters; the last-used tags and budget are remembered
- Explore map with a marker for every matching spot, sharing the feed's filters
- Create a spot: pin on the map or GPS, camera or gallery photo, caption, tags, budget, review, publish
- Like, save, comment and share; edit and delete your own spots; delete your own comments
- Profile with photo, bio, stats and your spots and the spots you liked; a private Saved list

What is missing or unverified is listed under [Known limitations](#known-limitations).

## Platforms

| Platform | State |
| --- | --- |
| Android | Supported. Built and run on an Android 16 emulator; see the [acceptance checklist](docs/acceptance-checklist.md) for what was exercised. |
| iOS | **Not built, not run, and no IPA exists.** See [iOS](#ios). |

App name `outspot`, version `1.0.0+1` (from `pubspec.yaml`), Android application ID `com.outspot.app`.

## Setup

You need:

- Flutter stable. CI uses 3.32.x (Dart 3.8), and `pubspec.lock` matches it. Newer versions work but rewrite SDK-pinned lines in `pubspec.lock`; do not commit those.
- Android Studio or the Android SDK command-line tools, JDK 17, and an emulator or a device with USB debugging.
- For the real backend, a Supabase project and the [Supabase CLI](https://supabase.com/docs/guides/cli).

```bash
git clone https://github.com/0x3mr/outspot.git
cd outspot
flutter pub get
flutter doctor
```

### Run without a backend

```bash
flutter run --dart-define=OUTSPOT_PREVIEW=true
```

Preview mode uses in-memory sample data. Everything works for the session but is lost on restart, and photos are not uploaded, so a published spot or new profile photo shows its placeholder.

### Run with Supabase

1. Create a Supabase project, then apply the migrations. `db push` runs them in file-name order:

   ```bash
   supabase link --project-ref <project-ref>
   supabase db push
   ```

   | Order | Migration | Adds |
   | --- | --- | --- |
   | 1 | `202611280001_phase2_foundation.sql` | Tables, row-level security, grants, the `spot-images` and `avatars` buckets |
   | 2 | `202612040001_spot_vocabulary_values.sql` | Rewrites old tag and budget labels to stable values |
   | 3 | `202612170001_write_integrity.sql` | Content, coordinate and image-owner checks |
   | 4 | `202612170002_retry_keys.sql` | Retry keys, so a repeated publish or comment cannot post twice |

2. Copy `supabase_config.example.json` to `supabase_config.json` (git-ignored) and enter the project URL and **publishable** key from the Connect panel. Never use a secret or service-role key in the app.
3. In **Authentication → URL Configuration → Redirect URLs**, add `com.outspot.app://login-callback`. Email confirmation links return to the app through it. Whether confirmation is required is set in the project's Auth settings.
4. Run the app:

   ```bash
   flutter run --dart-define-from-file=supabase_config.json
   ```

Without a valid configuration or the preview flag, the app opens a screen that explains what is missing.

## Test

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

GitHub Actions runs the same three checks on pull requests to `main`. `ClientException ... status 400` lines in the test output are expected: Flutter tests block network images and map tiles.

To test the SQL policies, run `bash supabase/tests/run_local.sh` with the PostgreSQL tools on `PATH`. It uses a temporary local cluster.

## Build a release APK

```bash
dart tool/check_release.dart <project-ref>
flutter build apk --release --dart-define-from-file=supabase_config.json
```

The first command must succeed before you build. It rejects preview mode, extra defines, another project's URL and keys that are not publishable. It cannot tell whether a key belongs to the project, so check sign-in and one write on the built app.

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`. Install it with `adb install -r <apk>`. It is a build artifact: attach it to a GitHub release or the course submission instead of committing it.

**Signing.** Without `android/key.properties` the release is signed with your machine's debug key. That is enough to install and demo, but an update signed on another machine will not install over it, and app stores reject it. To use a private key, create one and keep it and its passwords out of Git:

```bash
keytool -genkey -v -keystore outspot.jks -keyalg RSA -keysize 2048 -validity 10000 -alias outspot
```

```properties
# android/key.properties (git-ignored; storeFile is relative to android/)
storeFile=../outspot.jks
storePassword=<store password>
keyAlias=outspot
keyPassword=<key password>
```

**Icon and splash.** The launcher icon and splash are a temporary mark. To replace them, edit `ic_launcher_foreground.xml`, `ic_launcher_background.xml` and `splash_logo.xml` in `android/app/src/main/res/drawable/`, and the `mipmap-*/ic_launcher.png` files used before Android 8.

**Credential check.** Before a release, look for secrets in the history and review matches privately:

```bash
git log --all --name-only --format= -i -G 'service.role|sb_secret_|eyJ[A-Za-z0-9_-]{15}|gh[pousr]_|github_pat_|PRIVATE KEY|(password|token|secret|api_key)\s*[:=]|postgres(ql)?://'
git log --all --name-only --format= | sort -u | grep -Ei '(\.env|\.pem|\.jks|key.properties|supabase_config.*json|keystore)'
```

If a privileged credential leaks, revoke or rotate it in the issuing service first, then remove it from builds and coordinate history cleanup with the maintainers.

### iOS

The Dart code has no Android-only features, but the repository has no `ios/` folder and nobody has built or run the app on iOS. Building needs macOS with Xcode. On a Mac:

1. Run `flutter create --platforms=ios --org com.outspot .` and set the bundle identifier to `com.outspot.app`.
2. In `ios/Runner/Info.plist`, add `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription` and `NSLocationWhenInUseUsageDescription`, and register the URL scheme `com.outspot.app`.
3. Run the app and go through the [acceptance checklist](docs/acceptance-checklist.md). Sign-in, the confirmation link, camera, gallery, location, map tiles and photo upload are all unverified on iOS.

## Project structure

```
lib/
  main.dart            Startup: picks Supabase or preview repositories, sets up providers
  app/                 MaterialApp shell and the configuration error screen
  core/                Theme, navigation, configuration, photo picker, shared widgets
  models/              Spot, Profile, Comment, filters, validation, tag/budget vocabulary
  data/repositories/   Repository contracts, Supabase and mock versions, providers
  data/preferences/    The last-used filter, kept on the device
  data/fixtures/       Sample data for preview and tests
  features/            One folder per feature: auth, feed, explore, search,
                       create_spot, spot_detail, saved, profile, navigation
supabase/migrations/   Database schema, policies and storage rules
supabase/tests/        SQL tests for policies and constraints
test/                  Unit and widget tests
tool/                  Release configuration check
```

Screens read state from `SpotProvider` and `AuthProvider`, which call `SpotRepository` and `AuthRepository`. Each repository has a Supabase and an in-memory version.

## Models, repositories and routes

Supabase access stays behind repositories and Provider state, so widgets never depend on the storage implementation.

**Models** (`lib/models/`)

| Model | Fields |
| --- | --- |
| `Profile` | `id`, `username`, `displayName?`, `avatarUrl?`, `bio?`, `joinedAt?` |
| `Spot` | `id`, `author` (`Profile`), `caption`, `createdAt`, `placeName?`, `latitude?`, `longitude?`, `photoReference?`, `tags`, `budgetLabel?`, `likeCount?` |
| `Comment` | `id`, `spotId`, `author` (`Profile`), `text`, `createdAt` |

**Repository** (`SpotRepository`): `listSpots` (newest first, keyset pages, optional `SpotFilter`), `listSpotsByAuthor` (one user's newest 100 spots for Profile), `getSpot`, `uploadSpotPhoto`, `deleteSpotPhoto`, `createSpot`, `editSpot`, `deleteSpot` (fails if no row was deleted), `isSpotLiked`, `likeSpot`, `unlikeSpot`, `isSpotSaved`, `saveSpot`, `unsaveSpot`, `listSavedSpots` (newest 100), `listLikedSpots` (latest 100 likes), `listComments` (latest 100), `addComment`, `deleteComment`. `SpotProvider` exposes the loaded feed and filter to widgets; its `savedRevision` and `postsRevision` counters tell Saved, Liked and Profile to reload after a change.

`AuthRepository` covers accounts, the profile row and `uploadAvatar`/`deleteAvatar`. `AuthProvider.updateProfile(profile, photo:)` uploads a new photo first, saves the row, then removes whichever file is no longer used. If the save fails it checks the stored row before removing the upload, because only the response may have been lost. If that check fails too, it keeps the upload.

**Tags, budgets, and search:** `SpotVocabulary` (`lib/models/spot_vocabulary.dart`) is the only list of tags and budgets. Records store its stable values (`good_for_studying`, `under_100_egp`); the UI shows its labels. Feed and Explore share one search/filter bar backed by `SpotProvider.filter`, so both show the same results. Active filters appear as removable chips with a Clear all action. When nothing matches, both screens show a no-match state with Clear filters, kept separate from the load-error state. A spot matches when it has every selected tag, the selected budget, and the search text in its caption or place name (case-insensitive substring; punctuation is ignored). Filtering runs in the Supabase query, so it covers all records, not just the loaded page. `FilterPreferences` stores the selected tags and budget with `shared_preferences` and restores them at startup; search text is not stored. Values saved before the vocabulary that the `202612040001` migration could not map are shown as stored but don't match any filter.

**Routes** (`AppRoutes`)

| Route | Screen | Argument |
| --- | --- | --- |
| `/login` | Welcome (initial route) | — |
| `/sign-in`, `/register` | Auth form | — |
| `/`, `/explore`, `/saved`, `/profile` | Main shell on that tab | — |
| `/create` → `/create/details` → `/create/review` | Create-a-spot flow | `CreateSpotReviewArgs` for review |
| `/spot-detail` | Spot detail | `Spot` |
| `/liked` | Spots the user liked, opened from Profile | — |
| `/profile/edit` | Edit profile; saves, then pops the saved `Profile` (stays open with the edits if saving fails) | `Profile` |

## Backend

### Access rules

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

`202612170002_retry_keys.sql` is required by this client. Spot and comment submissions use a unique per-author draft key. On an uncertain publish result, retry from the same review screen to reuse the photo and recover the existing row. Leaving that screen or restarting discards the retry key. Check the feed before creating another draft.

With `202612170001_write_integrity.sql`, existing rows remain readable. Before validating the new constraints, review older rows with incomplete coordinates, long captions or nonstandard image URLs with their owners. Such rows may require correction before edits.

Both buckets allow public downloads. Only the authenticated user's UUID folder permits metadata reads, uploads, replacements and removal. The database checks URL shape and owner path. It cannot establish that the host belongs to the configured project or that a file exists. The client checks the configured bucket URL before creating a spot or removing a photo. Storage cleanup after deletion or failed publication is best effort. Check for orphan files after interrupted requests.

Run `bash supabase/tests/run_local.sh` with PostgreSQL tools on PATH to test both SQL suites in a temporary, socket-only cluster with simulated Auth and Storage tables. Use `integrity.sql` only in this fixture. It exercises metadata writes directly. On Supabase use the Storage API with two test accounts to confirm public download, owner replacement and removal, and rejection of writes to the other account's path in each bucket.

## Services and limits

| Service | Used for | Limits to know |
| --- | --- | --- |
| Supabase Free | Accounts, database, photos | 2 active projects, 500 MB database, 1 GB files, 5 GB egress, 50,000 monthly users. Projects pause after about a week without activity. No paid add-on is used. Recheck [pricing](https://supabase.com/pricing) and [pausing](https://supabase.com/docs/guides/platform/free-project-pausing); terms change. |
| OpenStreetMap standard tiles | Map images | Free and best-effort, under the [tile usage policy](https://operations.osmfoundation.org/policies/tiles/). |

For map tiles the app uses the documented URL, identifies itself as `com.outspot.app`, and always shows `© OpenStreetMap contributors`, linked to the licence. Viewed tiles are cached on the device (about 100 MB, honouring the server's expiry headers). Expired tiles need a connection. There is no offline download or area prefetch, and none may be added while using this server. When tiles fail, a **Retry map tiles** button appears; the pin, coordinates and markers keep working.

**First-release limits.** The feed loads 20 spots at a time. Opening Explore loads the remaining matching spots in one request, up to the newest 500 in total. Profile, Saved, Liked and a spot's comments load the newest 100 records; beyond that, counts show `100+`. Photos are decoded at screen width and kept in memory only, so they download again after a restart. Tabs load the first time they are opened.

## Troubleshooting

| Problem | Fix |
| --- | --- |
| "Supabase is not configured" screen | Pass `--dart-define-from-file=supabase_config.json` or the preview flag. |
| Everything fails to load, or `Failed host lookup` | The Supabase project is probably paused. Open its dashboard and resume it, then wait a few minutes. |
| Publishing fails, or an error mentions `request_key` | A migration is missing. Run `supabase db push`. |
| Confirmation email opens a web page instead of the app | Add `com.outspot.app://login-callback` to the project's redirect URLs. |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | The installed copy was signed with another key. Uninstall it first. |
| An older "outspot" stays installed beside the new one | It used the previous ID. Run `adb uninstall com.example.outspot`. |
| "Could not get your location" although permission is granted | Accept Google's location accuracy prompt. On an emulator, also set a point in **Extended controls → Location**. Or move the pin by hand. |
| Long `this and base files have different roots` traces while building on Windows | The project and the pub cache are on different drives. Kotlin falls back to a slower compile and the build continues. |
| `pubspec.lock` changes after `flutter pub get` | Your Flutter is newer than CI's. Run `git restore pubspec.lock` before committing. |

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

## Known limitations

- **iOS** is not built or verified; see [iOS](#ios).
- **Release sign-off:** the release APK passed a two-account run against the live backend on an emulator on 23 December 2026. Paging past 20 spots, the email confirmation link and a physical phone were not checked. Results are in the [acceptance checklist](docs/acceptance-checklist.md).
- **Sharing** sends the place name, caption and an OpenStreetMap link. There is no link that opens the spot in the app.
- **Expired sessions:** a session revoked elsewhere keeps working until its access token expires, up to an hour. When the refresh then fails, the app signs out: the current screen stays open, the next action that needs an account opens **Sign in**, and a relaunch starts signed out. Nothing is reported as saved.
- **Like counts** on feed cards refresh with the feed; other people's new likes appear after a pull to refresh.
- **Photo cleanup** is best effort. A request interrupted at the wrong moment can leave an unused file in storage.
- **Old records:** tags or budgets that migration 2 could not map are shown as stored but match no filter.
