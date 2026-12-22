# Demo script

About five minutes. Rehearse on the exact APK that will be submitted.

## The day before

1. Open the Supabase dashboard and check that the project is active. Free projects pause after about a week without activity, and resuming takes a few minutes.
2. Check that all four migrations are applied and that `com.outspot.app://login-callback` is an allowed redirect URL.
3. Build the APK as the [README](../README.md#build-a-release-apk) describes. Uninstall older copies from the demo phone, then install it.
4. Prepare two accounts with confirmed emails: a **presenter** and a **friend**. Agree on them in the team chat and keep the passwords out of the repository.
5. From the friend account, publish at least five spots around Cairo with real photos, mixed tags and mixed budgets. Add a few likes and comments.
6. From the presenter account, publish one **backup spot** with a photo, in case the camera or network fails.
7. Allow location and camera access, turn on location accuracy, and charge the phone.
8. Run the whole walkthrough once from a fresh launch.

## Walkthrough

| Step | Show | Say |
| --- | --- | --- |
| 1 | Launch and sign in as the presenter | Accounts use Supabase authentication; the session is kept after a restart |
| 2 | Scroll the feed, then filter by a tag and a budget (clear any filter left from the rehearsal first) | Small local places by mood and price, not star ratings |
| 3 | Open Explore with the filter still on, tap a marker, open the spot | Feed and map share one state through Provider |
| 4 | Clear filters, tap **+**, centre on GPS, adjust the pin, confirm | Location with a manual fallback |
| 5 | Take a photo, add name, caption, two tags and a budget, review, publish | The photo goes to storage and the record to PostgreSQL |
| 6 | Show the new spot at the top of the feed and on the map | One write updates every screen |
| 7 | Open a friend's spot; like, save and comment | The database allows one like per user and only your own writes |
| 8 | Tap **Share** on a spot, then open Saved, Profile and **Liked spots** | Saved is private; the profile shows your spots and the ones you liked |
| 9 | Close and reopen the app | The session and data are still there |

## If something fails

| Problem | Do this |
| --- | --- |
| Camera fails | Choose a photo from the gallery |
| GPS is slow or unavailable | Move the pin by hand |
| Publishing fails | Tap **Publish spot** again on the same screen; it cannot post twice. Otherwise show the backup spot |
| Map tiles do not load | Tap **Retry map tiles**; markers and coordinates still work |
| Server or venue network is down | Use a phone hotspot. As a last resort run a preview build, and say that it uses sample data |

## Questions to expect

- **Why Supabase?** Accounts, a relational database and file storage in one free service, with access rules enforced in the database.
- **What stops me editing someone else's spot?** Row-level security. Hiding the buttons is only for convenience.
- **Does it run on iOS?** It has not been built or tested there. Building needs a Mac.
- **What is missing?** See [Known limitations](../README.md#known-limitations).

## Rehearsal record

| Date | Build (commit) | Device | Accounts ready | Walkthrough complete | Notes |
| --- | --- | --- | --- | --- | --- |
| | | | | | Not rehearsed yet against the live server |

Before the demo, check that every open P0 issue is closed or has been discussed with the TA.
