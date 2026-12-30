# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

WiseFox is a personal-finance app (incomes, spendings, savings goals) built with Flutter on a Supabase backend. The UI is Cupertino-first and targets iOS and Android only. Bundle id / applicationId: `com.zephyro.wisefox`.

`docs/PLAN.md` holds the roadmap, the deferred Phase 8 (cloud project, release keystore, social sign-in, CI) and the intentional scope limits (dark mode, notifications, custom categories, currency conversion). The app runs only against the local Supabase stack today; never push `supabase/seed.sql` to a cloud project.

## Commands

```bash
flutter pub get
flutter run --dart-define-from-file=env/local.ios.json      # or env/local.android.json
flutter analyze
flutter test                                                # unit/widget tests; skips the integration tag
flutter test test/path/x_test.dart                          # one file
flutter test --plain-name "name" test/path/x_test.dart      # one test
flutter test -t integration --run-skipped -j 1 --dart-define-from-file=env/local.ios.json   # live tests; keep -j 1, files share seeded users
flutter test integration_test/session_flow_test.dart -d <device> --dart-define-from-file=env/local.ios.json   # one device test
tool/check.sh                                               # analyze → test → db reset → supabase test db → live tests
```

`tool/check.sh` needs `supabase start` and `env/local.ios.json`, wipes local data back to the seed, and does not run device tests. There is no codegen (JSON is mapped by hand) and no CI.

### Device tests

Run the matching test in `integration_test/` before signing off a change. Each file's header describes its steps. If one fails midway, run `supabase db reset` before rerunning.

| Test | Gates changes to | `supabase db reset` |
| --- | --- | --- |
| `session_flow_test` | session gate, shell, tabs, Home, Savings | before |
| `app_flow_test` | end to end: sign-up through account deletion | before |
| `transactions_flow_test` | transaction add/edit/delete | not needed |
| `transactions_savings_flow_test` | contributions, withdrawals, overdraw | before and after |
| `statistics_flow_test` | Statistics, Home's week chart | before and after |
| `settings_flow_test` | avatar, currency, Settings, account deletion | before and after |
| `password_reset_flow_test` | password reset | not needed |

### Setup and toolchain

- `Env.validate()` throws a `StateError` without the dart-defines. Copy `env/example.json` to `env/local.ios.json` (`http://127.0.0.1:55321`) and `env/local.android.json` (`http://10.0.2.2:55321`), both gitignored, and add the anon/publishable key from `supabase status`.
- Cleartext HTTP to the local stack works in Debug builds only.
- iOS plugins come through Swift Package Manager. There is no Podfile; don't run `pod install`.
- Android release builds need JDK 21 or newer: AGP 9.3.1's lint crashes on 17 (`List.removeLast()`), though debug builds work. Android Studio's bundled Java 25 works: `flutter config --jdk-dir="/Applications/Android Studio.app/Contents/jbr/Contents/Home"`.
- The Gradle, AGP and Kotlin versions match Flutter 3.50.4's app template (9.5.0 / 9.3.1 / 2.4.20). Flutter refuses to build below its minimums, so check them after a Flutter upgrade.
- App icons: edit the PNGs in `assets/launcher/`, then run `dart run flutter_launcher_icons`; don't edit the generated files.

## Local Supabase

```bash
supabase start
supabase status         # URLs and keys
supabase db reset       # re-apply migrations + seed.sql
supabase test db        # pgTAP tests in supabase/tests/
supabase db lint
```

- Ports: API 55321, Postgres 55322, Studio 55323, Mailpit 55324 (reset codes land there).
- Seeded logins, password `password123`: `demo@wisefox.test` (about six months of data, 3 goals) and `second@wisefox.test`.
- Change the schema only with `supabase migration new <name>`, never in Studio, and cover policies, triggers and RPCs with pgTAP tests.
- A new table needs RLS policies and explicit grants: migrations revoke all from `anon` and `authenticated`, then grant back only what the app uses.

## Architecture

`lib/features/{authorization,dashboard,profile}/` follow clean architecture: `data/`, `domain/`, `presentation/`. Onboarding has only a store and screens. Transactions, statistics and savings all live in `dashboard`.

**Data flow.** Datasource → repository (`Either<Failure, T>`, fpdart) → use case (called like a function) → bloc (`fold`).
- Every datasource call runs inside `guardRemote` (`lib/core/errors/guard.dart`), which turns errors into a `ServerException` with a user-facing message; repositories map that to `Left(Failure)`. Blocs show `failure.displayMessage`.
- Only Postgres codes 22023, P0002 and 55000 pass the database's own message through. Raise one of those from an RPC when the user should see its text.
- `guardRemote` retries PGRST303 "JWT issued at future" (local clock skew right after sign-in). This is safe for writes, since PostgREST rejects the request before running SQL.
- Datasources get the user id from `_uid`, never `currentUser!`.

**DI** (`lib/dependency_injection.dart`, GetIt `di`). Register each new datasource, repository, use case and bloc there and add it to `test/di_smoke_test.dart`, which does not notice missing entries. Tests use `init(client: ...)` and call `di.reset()` between tests. Blocs are factories, so `di<XBloc>()` gives a new, disconnected instance; widgets use `context.read<XBloc>()`.

**Bloc lifetimes.** `SessionBloc` and `AuthBloc` are created in `main.dart`. `AuthenticatedShell` creates `DashboardBloc` and `ProfileBloc` per session and closes them on sign-out, so one user's data never reaches the next.

**State shape.** Each feature bloc has one Equatable state with `copyWith`.
- Handlers are registered on base event classes: fetches share a `droppable()` one, changes a `sequential()` one. A new change extends `DashboardMutationEvent`, `ProfileMutationEvent` or `AuthEvent` and gets a case in the handler's switch, not its own `on<Event>`. The bases are not sealed: a missing case throws in `DashboardBloc` and is silently ignored in the other two.
- Dashboard and profile changes report through a one-shot `action` with an increasing `id`: `pending`, then a result. Listeners compare the id in `listenWhen`. `AuthBloc` has no pending action; use `AuthState.started` for the loading dialog and `AuthState.actionChanged` for the result, filtered by `AuthOperation`.
- A dashboard change patches its own list with the row the server returned and never refetches. A fetch that overlapped a change discards its snapshot and retries, so any new way of patching lists must update `_mutationsApplied`.
- Profile changes reach the dashboard only because `AuthenticatedShellView` forwards them as `UserUpdated`.

**Session and navigation.** Imperative `Navigator`, no router.
- Only the gate in `lib/app.dart` moves between signed-out and signed-in screens, on `SessionStatus` changes. Never navigate by hand after sign-in, sign-up, reset, sign-out or account deletion.
- Password reset uses a 6-digit email code, with no deep links. A verified code opens a real Supabase session, so the status stays `recovering` until the new password is saved (`RecoveryFinished`). Leaving a reset screen sends `RecoveryAbandoned`, which signs that session out.
- Each tab has its own navigator, so pushed screens keep the tab bar. Link to another tab with `switchTab`, `showTransactions` or `showStatistics`, never a push.

**Feedback.** Modal dialogs are for changes only; fetch progress and errors show inline.
- `DashboardFeedbackListener` and `ProfileFeedbackListener`, mounted once in `AuthenticatedShellView`, show all dialogs and toasts for those blocs. Screens don't add their own.
- Use `DialogHelpers`, and close a screen after its own change with `closeRoute(context)`; a plain `pop()` could close a dialog on top instead.

## Data rules

- Categories are stored as title-case strings ("Pocket Money"). A new one needs the Dart enum mapper and a migration changing the check constraint; unknown values silently read as `other`.
- Parse rows with `lib/core/utilities/parse.dart`. Write `incomes.date` and `spendings.date` with `toDbTimestamp` (UTC) and `savings.deadline` with `toDbDate`; mixing them shifts the day.
- Insert/update JSON never includes `id` or `user_id`. Updates and deletes filter on both and return the row through `.select()`.
- Clients can't update `savings.saved_amount`. Use the `add_saving_contribution` RPC (negative amount = withdrawal). `saving_contributions` is append-only for clients. Creating a goal with `saved_amount > 0` writes an "Opening deposit" by trigger, for API roles only.
- These guards are lifted inside the RPC by the transaction-local setting `wisefox.saving_contribution`; a new function running as the caller that touches either table must set and clear it.
- `contributionFailureMessage` matches the RPC's overdraw text by regex. Change the SQL message and `contribution_messages.dart` together.
- `profiles` rows come from the `on_auth_user_created` trigger. Clients can update only `first_name`, `last_name`, `avatar_path` and `currency`.
- `delete_my_account()` raises 55000 while avatar files remain, so `deleteAccount` must keep its order: clear `avatar_path`, remove files, call the RPC, sign out.
- Total balance is all-time income minus spending; savings are not subtracted. Currency only relabels amounts, it never converts them.
- PostgREST silently cuts responses at 1000 rows (`max_rows`). List queries go through `_selectAll` in the dashboard datasource, which pages; totals are summed in the app, so a truncated list means a wrong balance.

## Statistics and dates

- All statistics maths is in `dashboard/domain/services/finance_aggregator.dart`, as plain functions over the `DashboardBloc` lists. Home's week chart uses the same buckets as the Statistics Week view, so their totals must match.
- Build period edges with `DateTime(y, m, d)`, never by adding a `Duration` (DST). Weeks start on Monday; `start` is inclusive, `end` exclusive.
- A running period is compared only with the same stretch of the previous one; pass `now:` to `summarize`. Net change is an amount, never a percent.
- Anything that depends on the current time belongs in a `MinuteTicker` (in `home_screen.dart`).

## UI conventions

- Cupertino widgets from `package:cupertino_ui/cupertino_ui.dart`; `package:flutter/cupertino.dart` and `material.dart` are deprecated and fail `flutter analyze`. The theme (`lib/app.dart`) sets the brand colour and the font, separately for body, button, tab label and navigation bar text. Dialogs and action sheets ignore that font: style their text with `DialogHelpers.titleStyle`, `messageStyle` and `actionStyle`.
- The design is called Aurora: a night sky at the top of every screen, content on the snow below. Build screens from `AuroraPage` (header, slivers, optional fox and floating button; it handles the status bar, so no `SafeArea`; a pushed screen's Back row or a tab's title row goes in `titleBar`, which stays pinned; give `titleBarHeight` when it has a second row. The page keeps scrolled-to content clear of it), sheets from `showAuroraSheet` and `AuroraSheet`, and the parts in `aurora_buttons.dart` and `aurora_content.dart`, all in `lib/core/common/widgets/`. One lilac `AuroraButton` per screen is the main action. Glass is for controls only, from `glass.dart`: `SkyGlass` and `SkyIconButton` on the sky don't blur, while the tab bar, the title strip and `AddFab` blur what scrolls under them with `glassFilter`. Cards, rows, charts, sheets and the keypad stay solid. A `BackdropFilter` inside an `Opacity` can't see the page, so fade it through its colours. No other gradients or shadows, and visible copy is in sentence case.
- The tab bar is `GlassTabBar`, a floating glass capsule that pages scroll under. Inside a tab, `MediaQuery.paddingOf(context).bottom` includes it: end every scrolling page with that padding, and use `AuroraFill` for empty, error and loading states. Tests tap tabs by key (`tab-0` to `tab-3`).
- Put opacity in a gradient's colours, not in a `ColorFilter`, when the stroke is also blurred: Impeller ignores the filter, so devices draw it at full strength while test renders look right. Check sky colours and contrast on a simulator.
- Money sheets use `AmountDisplay` and `AmountKeypad` (`amount_entry.dart`), not a text field; the pad hides while the system keyboard is open.
- Size with flutter_screenutil against 393x873: `.w`/`.h` for sizes, `.r` for radius, padding and squares, `.sp` for fonts. Wrap amounts in `FittedBox(fit: BoxFit.scaleDown)` or ellipsize them.
- Colours go in `AppColors`, with no `Color(0x...)` elsewhere in `lib/`. `auroraGreen` and `lilac` are too light for text on `snow` (use `incomeText` and `link`), and secondary text is `haze` on the sky and `muted` on the snow. Category colours come from `CategoryTint` (`category_icons.dart`).
- Bundled font weights are 400 to 800. Use w800 for the heaviest headings, never `FontWeight.bold`.
- Tap targets are at least an unscaled 44 px, and icon-only buttons need a `semanticLabel`. `Semantics(excludeSemantics: true)` around a tappable widget must declare `onTap` (and `onLongPress`). Add new screens and sheets to `test/accessibility_test.dart`; it covers ready states and the tabs' failed first load, not loading or empty states.
- Reference assets through `AppAssets`, adding the file and its constant together, or `asset_paths_test` fails.
- Large totals show the currency (`formatMoney`); rows and small figures use `plainAmount` with the full amount as their semantics label. Format dates with `shortDate` and `relativeTime` (`formatters.dart`). A new currency needs entries in both `currencySymbols` and `currencyNames`.
- `CustomTextField` (profile/dashboard) and `RoundedTextField` (auth) must sit in a `Form`; setting `controller.text` is enough to prefill them. Use `Validators`, and never `.trim()` a password.
- Money fields use `DecimalAmountFormatter`; compare money caps in whole cents.
- Form sheets pop the entry and never dispatch; the calling screen sends the event. Put the keyboard inset on the sheet's outer padding, not inside the scroll view.
- Inside a tab, `CupertinoTabScaffold` strips the keyboard from `MediaQuery.viewInsets`; use `KeyboardAware`. It also shrinks pages below the one being typed in, so their fixed-height content must scroll.
- Build avatar URLs with `avatarUrlOf(user)`. Each upload has a new object name, so no cache-busting is needed.
- The photo picker can outlive the session: check `bloc.isClosed` after awaiting it.

## Testing notes

- `tester.pumpApp(...)` (`test/helpers/pump_app.dart`) sets up ScreenUtil and `CupertinoApp`; `test/helpers/live_supabase.dart` has the live-client helpers. `bloc_test` and `mocktail` are available.
- A visible spinner never settles: use `pump(Duration)`, or `pumpUntil` and `tapWhenSteady` (`integration_test/helpers.dart`) on a device.
- The tab screens take a `clock:` that fixes "now", but the `.route`/`.show` helpers of `SavingDetailScreen`, `SavingsBottomSheet` and `ContributionSheet` don't pass one; build those widgets directly.
- Type amounts in widget and device tests by tapping `keypad-*` keys (`typeAmount` in `integration_test/helpers.dart`); `enterText` can't reach them. Enter the amount before the description or note.
- Widgets carry `ValueKey`s (`home-*`, `transaction-*`, `stats-*`, `saving-*`, `settings-*`); grep the screen before writing a finder.
- Charts draw on a canvas: read `tester.widget<BarChart>(...).data.barGroups`, and scope finders to `StatisticsScreen`, since Home's chart shares the key offstage.
- Tests that show Settings must call `PackageInfo.setMockInitialValues`.

## Platform

- Android release builds are still signed with the debug key.
- The app draws behind Android's navigation bar (`SystemUiMode.edgeToEdge` in `main.dart`), so anything at the bottom of a screen or sheet needs `MediaQuery` bottom padding. `AuroraPage.overlayStyle` sets the bar's colours; use it for new full-screen pages.
- Mirror any change to `values-v31/styles.xml` in `values-night-v31/styles.xml`.
- Portrait lock is set in `main.dart`, `AndroidManifest.xml` and `Info.plist`; it is best effort on iPad and large-screen Android, neither of which was tested.
