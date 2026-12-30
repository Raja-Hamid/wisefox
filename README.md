# WiseFox

A personal finance tracker for iOS and Android: incomes, spendings and savings
goals. Built with Flutter (Cupertino UI, BLoC) on a Supabase backend.

## Requirements

- Flutter 3.47 or newer (needed by `cupertino_ui` / `material_ui`)
- Supabase CLI and Docker, for the local backend
- Xcode (iOS) and/or the Android SDK

## Local backend

The schema, policies, seed data and database tests live in `supabase/`.
`supabase/migrations/` is the source of truth for the schema.

```bash
supabase start        # start the local stack (Docker)
supabase status       # print the URLs and keys
supabase db reset     # re-apply migrations + seed.sql
supabase test db      # run the pgTAP tests in supabase/tests
supabase stop
```

Local ports (moved off the defaults in `supabase/config.toml`):

| Service | URL |
| --- | --- |
| API | http://127.0.0.1:55321 |
| Studio | http://127.0.0.1:55323 |
| Mailpit (auth emails, e.g. reset codes) | http://127.0.0.1:55324 |
| Postgres | postgresql://postgres:postgres@127.0.0.1:55322/postgres |

Seeded logins (password `password123`): `demo@wisefox.test` (about six months
of data) and `second@wisefox.test`.

## App configuration

The Supabase URL and key are passed at build time with `--dart-define-from-file`.
Copy `env/example.json` to `env/local.ios.json` and `env/local.android.json`
(both gitignored) and fill in the anon/publishable key from `supabase status`:

- iOS simulator: `"SUPABASE_URL": "http://127.0.0.1:55321"`
- Android emulator: `"SUPABASE_URL": "http://10.0.2.2:55321"`

```bash
flutter pub get
flutter run --dart-define-from-file=env/local.ios.json
flutter run --dart-define-from-file=env/local.android.json
```

VS Code launch configurations for both are in `.vscode/launch.json`.

## Tests

```bash
flutter analyze
flutter test                     # unit and widget tests; skips the integration suite
flutter test -t integration --run-skipped -j 1 --dart-define-from-file=env/local.ios.json
                                 # live smoke tests against the local stack
```
