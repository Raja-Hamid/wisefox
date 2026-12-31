<div align="center">

<img src="docs/media/icon.webp" width="112" alt="WiseFox app icon">

# WiseFox

**Know where your money goes.**

A personal finance app for iOS and Android. Add what comes in and what goes
out, see it by week, month or year, and save toward goals.

Built with Flutter and Supabase.

<img src="docs/media/demo.webp" width="300" alt="Walkthrough of WiseFox: the home screen, adding a spending, statistics, and a savings goal">

[Watch the full-quality video](docs/media/demo.mp4)

</div>

## Screenshots

| Home | Transactions | Add spending | Statistics |
| :---: | :---: | :---: | :---: |
| <img src="docs/media/home.webp" width="200" alt="Home, with the total balance, this week's spending and recent spendings"> | <img src="docs/media/transactions.webp" width="200" alt="Transactions grouped by day"> | <img src="docs/media/add-spending.webp" width="200" alt="Adding a spending with the number pad"> | <img src="docs/media/statistics.webp" width="200" alt="Statistics for one month"> |

| Savings | Savings goal | Welcome | Sign in |
| :---: | :---: | :---: | :---: |
| <img src="docs/media/savings.webp" width="200" alt="Three savings goals with their progress"> | <img src="docs/media/goal.webp" width="200" alt="One goal, with its progress and history"> | <img src="docs/media/welcome.webp" width="200" alt="Welcome screen"> | <img src="docs/media/sign-in.webp" width="200" alt="Sign in screen"> |

The screenshots and video show made-up demo data on an iPhone 17 simulator.

## Features

- **Home:** total balance, money in and out this month, this week's spending
  and the latest entries.
- **Transactions:** add, edit and delete incomes and spendings, grouped by day,
  for this month, last month, the last 3 months, this year or all time.
- **Statistics:** income, spending and net by week, month or year, compared with
  the period before, with charts by category and income source.
- **Savings goals:** set a target and a deadline, add or withdraw money, and see
  the history and how much to save each month to get there.
- **Account:** email sign-up, password reset with a 6-digit code, profile photo,
  display currency and account deletion.
- **Accessibility:** screen reader labels, large text, high contrast and reduced
  motion are supported.

## How it is built

| Part | What it uses |
| --- | --- |
| App | Flutter with Cupertino widgets, for iOS and Android |
| State | BLoC, with `get_it` for dependencies and `fpdart` for errors |
| Structure | Clean architecture: `data`, `domain` and `presentation` per feature |
| Backend | Supabase: Postgres, Auth and Storage |
| Data access | Row level security, so each user reads and writes only their own rows |
| Charts | `fl_chart` |

The app currently runs against a local Supabase stack; there is no hosted
backend yet. The roadmap is in [docs/PLAN.md](docs/PLAN.md).

## Requirements

- Flutter 3.50.4, the version the app is built and tested with
- Supabase CLI and Docker, for the local backend
- Xcode (iOS) and/or the Android SDK

## Quick start

```bash
git clone https://github.com/Raja-Hamid/wisefox.git
cd wisefox
supabase start
supabase status                               # copy the publishable (anon) key
cp env/example.json env/local.ios.json        # paste the key here
flutter pub get
flutter run --dart-define-from-file=env/local.ios.json
```

Then sign in with a demo account from [Local backend](#local-backend).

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

`tool/check.sh` runs the analyzer, the unit tests, the database tests and the
live tests in one go. It resets the local database first.

The on-device tests in `integration_test/` walk through the real app on a
simulator, one file at a time:

```bash
flutter test integration_test/session_flow_test.dart -d <device> \
  --dart-define-from-file=env/local.ios.json
```
