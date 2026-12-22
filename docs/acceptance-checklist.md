# Acceptance checklist

Run on a real Android build against the Supabase project (`--dart-define-from-file=supabase_config.json`), starting from a clean install or cleared app data. Use two accounts, **A** and **B**. Record each case as pass/fail; file every failure with the screen, account, and exact steps.

**Core journey (P2-08.1)**

1. Register A; confirm the email if the project requires it, then sign in. Invalid credentials show a message and no crash.
2. Feed loads newest first; pull to refresh works; **Load more spots** appears only when there are more.
3. Explore shows a marker for every spot with coordinates, including spots beyond the feed's first 20; tapping a marker opens its preview, then its detail.
4. As A, tap **+**: center on the current location (allow the permission), move the pin, and confirm.
5. Take a photo with the camera, then replace it from the gallery; pick two tags and a budget; preview; publish once. Leaving the place name empty is allowed.
6. The new spot appears at the top of Feed and as a marker at the chosen point, with its photo, tags, and budget.
7. Filters: pick a tag, then a tag plus a budget, then search a word from the caption; Feed and Explore show the same results. Clear all restores everything. Set a tag and a budget, force-stop and relaunch: both are still applied. A term with no match shows **No matching spots**.
8. Sign out, register B. B sees A's spot, likes it, saves it, and comments; the like count, Saved list, and comment persist after leaving and reopening the spot. The spot is listed under **Profile → Liked spots** until B unlikes it. **Share** opens the system sheet with the place, caption and map link.
9. B edits the profile (display name, bio, photo from camera or gallery); the change shows on Profile, B's spot cards and B's comments. Remove photo brings back the initial.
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
| No internet while saving a new profile photo | Error under **Save changes**; the edits and photo stay for a retry; the old photo is still used. |
| No internet while liking/saving/commenting | Error message; the UI does not keep showing an unsaved like, save, or comment. |
| Filters with no match vs. no internet | **No matching spots** vs. **Something went wrong**: two different states. |
| Expired session (sign out on another device or revoke) | The next action asks the user to sign in again; nothing is reported as saved. |
| Empty feed (no spots) | **No spots yet** empty state; pull to refresh still works. |

## Live run on an earlier build (#58, #59)

2026-12-05 · debug APK on an Android emulator · Supabase project `outspot-qa` · two accounts · `main@2a5f915`

All core cases and all recovery cases passed after two fixes (#107, #108). **Load more spots** was not exercised because there were fewer than 20 spots. Results per case are in [#58](https://github.com/0x3mr/outspot/issues/58) and [#59](https://github.com/0x3mr/outspot/issues/59). The app has changed since, so the release candidate still needs its own run.

## Phase 3 regression record (#68)

2026-12-17 · Codex · Outspot 1.0.0+1 · Flutter 3.47.7 on Linux · headless, no release APK. Formatting and analysis passed, 144 tests passed with `flutter test --no-pub --concurrency=1`, and both isolated PostgreSQL suites passed. No live Auth, Storage, GPS, tile delivery or device persistence was exercised.

P3-03 widget checks passed at 320×568 and 430×932 logical pixels with 160% text and simulated keyboard insets. On Android, repeat sign-in, registration, profile editing, caption and comment entry with a real keyboard. Check that the submit controls and validation messages remain reachable.

Use the numbered core journey and recovery cases above on the merged Android release candidate after #70, #71, #72 and #75. Record date, tester, device, version, commit and pass/fail per row. Run restart checks **before** deleting the spot, then verify deletion after another restart. Link any failure to reproduction steps.

| Case | Headless coverage that passed | Android RC |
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

## Release candidate record (#79)

2026-12-22 · Outspot 1.0.0+1 · commit `b780c58` · Flutter 3.47.8 · Android 16 emulator (1080×2400), driven through adb

Two release APKs were installed:

- **Preview** (`OUTSPOT_PREVIEW=true`, sample data) for the journey below. It was built just before `b780c58`; the only difference is a spacing fix on the map preview card. A later fix to failed profile-photo saves is covered by a widget test.
- **Live configuration**, built with the documented command. `check_release.dart` passed. It installed as `outspot` 1.0.0 and started cleanly, but the project's Supabase address did not resolve. Sign-in showed a connection message and Feed showed **Something went wrong** with **Try again**.

There were no app crashes or Flutter errors in the device log. "Preview" below means the interface passed with sample data. **Every case still needs a pass against the live project before sign-off.**

| Case | Result on the preview APK | Still open |
| --- | --- | --- |
| Install, icon, name, splash | Pass | Physical phone |
| 1 | Preview: empty-field validation, registration, sign-in | Real accounts, email confirmation, wrong password |
| 2 | Preview: feed loads, new spot first | Refresh and paging with live data |
| 3 | Pass with live map tiles: markers, preview card, attribution link | Opening the detail from the preview card |
| 4 | Permission granted, pin moved by hand and confirmed | GPS centring |
| 5 | Preview: camera photo, two tags, budget, review, publish | Replacing from the gallery, upload |
| 6 | Preview: new spot first in Feed and in Profile | Marker position, photo from storage |
| 7 | Preview: tag plus budget filter shared by Explore and Feed, clear | Text search, no match |
| 8 | Preview: like 24→25, save, comment, Saved list | Second account, persistence |
| 9 | Preview: bio and gallery photo saved | Photo shown from storage, remove photo |
| 10 | Preview: own spot edited and deleted, gone from Explore and Profile | Second account cannot edit |
| 11 | Not possible in preview (data is in memory) | All of it |
| Location unavailable | Pass: accuracy prompt declined, message shown, manual pin worked | Permission denied |
| Repeated **Publish** taps | Preview: three quick taps, one spot | Live row count |
| Map tiles offline | Pass: unexpired tiles shown after a restart, **Retry map tiles** recovered the rest | None |
| Server unreachable | Pass on the live build for sign-in and Feed | Explore, Saved, Profile, publish, interactions |
| Other recovery cases | Not run | All |

**Later additions**, checked the same day on a new preview APK, same emulator:

| Addition | Result | Still open |
| --- | --- | --- |
| Last-used filter | Pass: tag and budget still applied after a force-stop | None |
| Liked spots | Preview: liked spot listed in Profile with its new count | Live data, two accounts |
| Every matching spot on Explore | Widget test with 51 spots; the sample data has only 6 | Live data beyond 20 spots |
| Spot without a place name | Preview: published, shown in Feed and as **Unnamed place** on the map | Live publish |
| Share | Pass: system sheet with place, caption and map link | Sending to a real app |
