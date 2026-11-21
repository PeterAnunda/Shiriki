# Shiriki

Lend, borrow and give things with your neighbours. Android and web, built with Flutter and Firebase.

## How it works

- **Sign in** with a phone number (SMS code).
- **Set your area.** Shiriki stores an approximate location only: a geohash cell about 1 km across, never an exact point.
- **Post items** to lend or give away, with up to four photos.
- **Browse nearby** within 2, 5, 10 or 25 km, filtered by category or search.

### Finding items near you

Each location is stored as a 6-character geohash. To search a radius, the app picks the finest geohash precision whose cells are at least that radius wide, then runs one range query for the cell around you and one for each of its eight neighbours. Results are merged, filtered by true (haversine) distance and sorted closest first. See `lib/core/geo.dart` and `ItemRepository.nearby`.

## Project layout

```
lib/
  core/        geohash maths, validators, town list
  models/      Item, Profile, categories
  data/        Firebase repositories and the location service
  features/    screens: auth, profile, browse, items, home shell
  providers.dart, router.dart, theme.dart
test/          unit and widget tests
rules-tests/   Firestore and Storage security-rule tests (run against the emulator)
```

## Running locally

Needs Flutter (stable), Node 22 and Java 21.

```bash
flutter pub get
cd rules-tests && npm ci && cd ..
npx --prefix rules-tests firebase emulators:start --project demo-shiriki
flutter run -d chrome --dart-define=USE_EMULATOR=true
```

On the Auth emulator, any phone number works and the code appears in the emulator UI at http://localhost:4000.

## Connecting a real Firebase project

1. Create the project in the Firebase console and enable Phone sign-in, Firestore and Storage.
2. Run `flutterfire configure` to replace `lib/firebase_options.dart`.
3. For Android phone sign-in, add the app's SHA-1 and SHA-256 fingerprints in the Firebase console.
4. Deploy rules and indexes: `firebase deploy --only firestore,storage`.

Never commit service-account keys.

## CI

Every push runs `.github/workflows/ci.yml`: analyzer, tests, security-rule tests, and release builds for the web and Android. The APK and web build are attached to each successful run.
