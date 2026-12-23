# Publishing Dandy Drift on Google Play: step by step

Everything the game needs is ready. These are the steps only the account owner can do, plus the answers to fill in.

## 1. Create the developer account (one time)
1. Go to https://play.google.com/console and sign in with the Google account that should own the game.
2. Choose a **Personal** account, pay the **one-time US$25** fee, and complete **identity verification** (government ID).
3. Accept the Developer Distribution Agreement.

## 2. Create the app
**Home → Create app**
- App name: `Dandy Drift`
- Default language: English
- App or game: **Game**
- Free or paid: **Free**
- Tick the declarations (Developer Program Policies, US export laws).

## 3. Main store listing
Copy the texts from [`listing.md`](listing.md) and upload the graphics from this folder:
- App icon → `app-icon-512.png`
- Feature graphic → `feature-graphic-1024x500.png`
- Phone screenshots → all 5 files in `screenshots/`

## 4. App content (Policy → App content)
| Section | Answer |
|---|---|
| Privacy policy | `https://github.com/AdityaMalu/dandy-drift/blob/main/PRIVACY.md` |
| Ads | **No**, the app does not contain ads |
| App access | **All functionality is available without special access** |
| Content rating | Take the IARC questionnaire: category **Game**. Answer **No** to violence, fear, sexuality, language, controlled substances, gambling, sharing location and digital purchases. Answer **Yes** if asked whether players can see content made by other players (leaderboard names; they are filtered and can be reported). Expected rating: *Everyone / PEGI 3*. |
| Target audience | Recommended: **13+**. Choosing ages under 13 adds Google's Families policy requirements (the game would mostly meet them, but it means more review). |
| Data safety | **Yes**, the app collects data, and **No**, it does not share it. Declare *User IDs* (a random player ID), *Other user-generated content* (the name a player picks) and *Other actions* (scores). For each: optional, used for app functionality. Encrypted in transit: **Yes**. Users can request deletion: **Yes** (SCORES → LEAVE). |
| Advertising ID | **No**, the app does not use an advertising ID |
| Government apps, financial features, health, news | **No** / not applicable |

**Store settings:** category **Casual**, and a contact email (shown publicly on the store page).

## 5. Closed test (required for new personal accounts)
1. **Test and release → Testing → Closed testing → Create track.**
2. **Create release** and upload `build/android/DandyDrift.aab`.
   - When asked about app signing, keep **Google Play App Signing** (recommended). The keystore in `keys/` becomes your **upload key**.
3. **Testers:** create an email list with **at least 12 testers** (Gmail addresses of friends/family with Android phones).
4. Send them the opt-in link from the track page. Each tester must accept, install and **stay opted in for 14 days in a row**. Ask them to actually play now and then.
5. Don't pause or stop the closed track during the 14 days.

## 6. Production
After 14 days with 12+ testers, Play Console unlocks **Apply for production**. Answer the short questionnaire about your test.
Once approved, create a **Production** release with the same AAB (or a newer one) and send it for review (usually a few days).

## Updating the game later
Every new upload needs a higher **version code**. Bump `version/code` (and `version/name`) in `export_presets.cfg`, then rebuild:
```bash
godot --headless --path . --export-release "Android Play Store" ../build/android/DandyDrift.aab
```
with the signing environment variables set (see the main README). Always sign with the same upload key in `keys/`, and keep it backed up.
