# Outspot: final report

SWAPD 402 Mobile Application Development · Version 1.0.0+1 · 22 December 2026

## 1. Purpose and users

Outspot is an Android app, written in Flutter, for discovering and sharing places worth visiting. Recommendations for small local places are usually scattered across group chats and stories. Outspot keeps them in one place and attaches each one to a photo, an exact map pin, tags and a budget.

It is meant for university students looking for affordable places to study or meet, young adults planning outings on a budget, and local explorers who like documenting places. The original idea is in the [Phase 1 concept](phase-1-concept.md).

## 2. Features by phase

| Phase | Delivered |
| --- | --- |
| 1: Concept and UI | App shell, theme, navigation and every main screen on sample data behind a repository contract |
| 2: Core functions and data | Supabase accounts and database; Provider state; publishing with location and photo; live feed, detail and map; likes, saves and comments; profile editing; search and filters |
| 3: Finalization | Database integrity rules and retry-safe writes; wider tests; remembered filters, liked spots and sharing; accessibility and permission recovery; bounded queries, sized photos and cached map tiles; profile photos; app identity, icon and splash; release APK; documentation |

### Finding places

The feed lists the newest spots 20 at a time. Search covers place names and captions, and filters combine tags with a budget. The app remembers the last-used tags and budget on the device. The Explore map shares the same filters, shows every matching spot (up to the newest 500) and opens a preview when a marker is tapped.

| Feed | Filters | Explore |
| --- | --- | --- |
| <img src="screenshots/03-feed.jpg" width="220" alt="Feed"> | <img src="screenshots/12-filters.jpg" width="220" alt="Filters"> | <img src="screenshots/05-explore.jpg" width="220" alt="Explore map"> |

### Sharing a place

The user places a pin by moving the map or using GPS, adds a photo from the camera or gallery, and fills in the caption and, optionally, a place name, tags and a budget. A review screen comes before publishing. If publishing fails, the draft stays and can be retried without creating a second spot.

| Location | Details | Review |
| --- | --- | --- |
| <img src="screenshots/06-create-location.jpg" width="220" alt="Choose a location"> | <img src="screenshots/07-create-details.jpg" width="220" alt="Spot details"> | <img src="screenshots/11-create-review.jpg" width="220" alt="Review"> |

### Interacting

Users can like, save, comment on and share a spot, and delete their own comments. The author can edit or delete the spot. Saved spots are private. Sharing opens the phone's share sheet with the place, caption and a map link.

| Spot detail | Saved |
| --- | --- |
| <img src="screenshots/04-spot-detail.jpg" width="220" alt="Spot detail with like, save and comments"> | <img src="screenshots/08-saved.jpg" width="220" alt="Saved places"> |

### Accounts

Registration validates each field. A profile has a display name, username, bio and photo, and shows the user's spots and the likes they received. It also opens the lists of saved and liked spots.

| Registration | Profile | Edit profile |
| --- | --- | --- |
| <img src="screenshots/02-register-validation.jpg" width="220" alt="Registration validation"> | <img src="screenshots/09-profile.jpg" width="220" alt="Profile"> | <img src="screenshots/10-edit-profile.jpg" width="220" alt="Edit profile with a new photo"> |

**About these screenshots.** They come from a release build on an Android 16 emulator in preview mode, which uses sample data. Preview mode does not upload photos, so saved spots show a placeholder. The place photo is the emulator's simulated camera. Map tiles are live OpenStreetMap data.

## 3. Technology

| Part | Choice |
| --- | --- |
| App | Flutter (CI on 3.32.x; this release built with 3.47.8), Dart, Material 3 |
| State | Provider |
| Backend | Supabase: email authentication, PostgreSQL, file storage |
| Map | flutter_map 8.3 with OpenStreetMap standard tiles |
| Device | geolocator (GPS), image_picker (camera and gallery), url_launcher (links), share_plus (share sheet) |
| On-device storage | shared_preferences (last-used filter) |
| Checks | GitHub Actions: format, analysis and tests on each pull request |

Screens talk to two providers, which call repository contracts. Each contract has a Supabase version and an in-memory version, so the interface can be tested and shown without a server.

## 4. Data model

| Table | Holds | Key rules |
| --- | --- | --- |
| `profiles` | Username, display name, bio, photo URL | One per account; usernames unique ignoring case; bio up to 160 characters |
| `spots` | Author, place, caption, photo, coordinates, tags, budget | Caption up to 280 characters; latitude and longitude set together |
| `spot_likes` | User and spot | One like per user per spot |
| `saved_spots` | User and spot | One save per user per spot; visible only to that user |
| `comments` | Author, spot, text | Not blank; up to 2000 characters |

Deleting a spot deletes its likes, saves and comments. `spots` and `comments` also store a retry key that is unique per author, so a repeated request cannot post twice.

## 5. Security

- **Row-level security** on every table lets users write only their own records. Column grants stop clients from changing ownership or creation times.
- **Storage rules** limit uploads and deletions to the user's own folder. Uploaded photos are publicly readable.
- **Only the publishable key** ships in the app. A build check rejects secret keys, preview mode and another project's URL.
- **Configuration and signing files** are ignored by Git.

The README has the [full access table](../README.md#access-rules).

## 6. Testing

| Check | Result |
| --- | --- |
| Unit and widget tests | 169 passed, 22 December 2026, Flutter 3.47.8 |
| Static analysis and format | No issues |
| SQL policy and constraint suites | Passed 17 December 2026 on an isolated PostgreSQL; not repeated since, and no migration has changed |
| Two-account run on the live server, emulator | 5 December 2026, debug build of `2a5f915`: every core and failure case passed after two defects were fixed. Paging was not exercised, and the app has changed since |
| Release APK, preview mode, emulator | Main journey passed: register, browse, filter, map, create with camera photo, like, save, comment, edit and delete, profile photo |
| Release APK, real configuration, emulator | Installs and starts. The server could not be reached, and the app showed errors with a retry instead of crashing |

Case-by-case results are in the [acceptance checklist](acceptance-checklist.md).

## 7. Not verified

These features are implemented, but this release candidate has not been checked for them. Most of the server features passed in the 5 December run on an earlier build ([#58](https://github.com/0x3mr/outspot/issues/58), [#59](https://github.com/0x3mr/outspot/issues/59)):

- **Anything that needs the live server:** real sign-in and email confirmation, photo upload and display, data shared between two accounts, persistence after a restart, and session expiry. The project's Supabase address did not resolve on 22 December 2026.
- **Centring on GPS.** Google's location accuracy prompt was declined during the run. The app explained the problem and manual placement worked.
- **A physical Android phone.** Only an emulator was used.
- **iOS.** There is no iOS project folder or IPA, and nobody has built the app on a Mac.

## 8. Known limitations

- A shared spot is text with a map link; it does not open the app.
- Profile, Saved, Liked and comments load the newest 100 records.
- Photos are not kept on the device after the app closes.
- The free Supabase plan pauses inactive projects, so the project must be active before a demo.
- The APK is signed with a debug key unless a private key is configured, so it is not ready for an app store.
- The icon and splash are temporary.

The README lists the [remaining limitations](../README.md#known-limitations).

## 9. Team

Contributors in the repository history: Abdelrahman Abdelrassoul, Amr Abdelfattah and khalidmodev. The README lists [workstream ownership](../README.md#default-workstream-ownership-and-handoff), and the work is tracked in the repository's GitHub issues.
