# Shiriki

Lend, borrow and give things with your neighbours. Android and web, built with Flutter and Firebase.

## How it works

- **Sign in** with a link sent by email (no password), or with Google.
- **Set your area.** Shiriki stores an approximate location only: a geohash cell about 1 km across, never an exact point.
- **Post items** to lend or give away, with up to four photos (stored on Cloudinary).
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
rules-tests/   Firestore security-rule tests (run against the emulator)
tool/          screenshot tooling used by CI
```

## Running locally

Needs Flutter (stable), Node 22 and Java 21.

```bash
flutter pub get
npm ci --prefix rules-tests
rules-tests/node_modules/.bin/firebase emulators:start --project demo-shiriki --only auth,firestore
flutter run -d chrome --dart-define=USE_EMULATOR=true
```

Sign-in links sent while using the emulators appear in the emulator UI at http://localhost:4000 instead of an inbox.

## Services

- **Firebase** (project `shiriki-app-c28a7`, Spark plan): Authentication (email link, Google) and Firestore.
- **Cloudinary** (cloud `emlk9dsy`): item photos, uploaded through the unsigned preset `shiriki_items`.
  Firestore rules only accept photo URLs from this Cloudinary account.

## Secrets (GitHub Actions)

| Secret | Used for |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | The Android upload key (PKCS12, base64) used to sign release builds |
| `ANDROID_KEYSTORE_PASSWORD` | Its password |
| `FIREBASE_SERVICE_ACCOUNT` | Deploying Firestore rules and indexes from CI |

Keep a private backup of the upload key and its password. Never commit keys or service-account files.

## CI

The web app is at https://sharewithus.web.app (also https://shiriki-app-c28a7.web.app).

Every push runs `.github/workflows/ci.yml`: analyzer, tests, security-rule tests, and release builds for the web and Android. On `main` it also deploys the Firestore rules and indexes, and publishes screenshots of each screen to the `screenshots` branch. The APK and web build are attached to each successful run.
