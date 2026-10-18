# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

WiseFox is a personal-finance app (incomes, spendings, savings goals) built with Flutter on a Supabase backend. The UI is Cupertino-first and targets iOS and Android. Package `wisefox`, Dart SDK `^3.7.2`, bundle id / applicationId `com.zephyro.wisefox`. Only `android/` and `ios/` platform folders exist. The roadmap is `docs/PLAN.md`.

## Commands

```bash
flutter pub get
flutter run --dart-define-from-file=env/local.ios.json      # or env/local.android.json (see below)
flutter analyze
flutter test                                       # unit/widget tests; the integration tag is skipped by default (dart_test.yaml)
flutter test test/path/x_test.dart                 # single file
flutter test --plain-name "name" test/x_test.dart  # single test by name
flutter test -t integration --run-skipped -j 1 --dart-define-from-file=env/local.ios.json   # live smoke tests against local Supabase
flutter test integration_test/session_flow_test.dart -d <device> --dart-define-from-file=env/local.android.json   # on-device sign-in → tabs → sign-out (emulator: Pixel_7_Pro; use env/local.ios.json on an iOS simulator)
```

- The `-t integration` run only covers `test/`. `integration_test/session_flow_test.dart` needs a device or simulator and is a required gate before signing off any change to the session gate, the shell, tabs, Home or Savings: run `supabase db reset`, then the device command above. It checks the seeded balance, the greeting, the newest seeded income in the carousel and the seeded goals on the Savings tab.
- `integration_test/transactions_flow_test.dart` (same device command, as `second@wisefox.test`) adds, edits and deletes a spending and an income through the Transactions tab and checks the rows, Home's balance, Recent spendings and the carousel; it deletes its rows even on failure.
- `integration_test/transactions_savings_flow_test.dart` (same device command, as the demo user) adds an income of 1234 (Home's balance rises by 1234 and the income leads the carousel), edits it to 2000, deletes it, adds a spending, then on the seeded "Flutter course" goal adds 1000 and withdraws 500 (saved amount, progress, history and the `saving_contributions` rows are checked) and checks that an overdraw is refused by the form and by the RPC. Contributions are append-only for clients, so run `supabase db reset` before and after it.
- `integration_test/password_reset_flow_test.dart` (same device command) runs Forgot password → code read from Mailpit (`http://<api host>:55324`) → `VerifyResetCodeScreen` → the gate opens Home → the new password signs in. It uses `second@wisefox.test` and restores `password123` at the end. Shared device helpers are in `integration_test/helpers.dart`: `pumpUntil`, and `tapWhenSteady`, which waits for the target to stop moving while the keyboard animates.

- Android builds need JDK 17 or 21 (`flutter config --jdk-dir=<path>`); Android Studio's bundled Java 25 cannot run Gradle 8. Toolchain: Gradle 8.14.3, AGP 8.11.1, Kotlin 2.2.20 (Flutter 3.47's minimums). iOS builds need a full Xcode.
- There is no codegen (no freezed, json_serializable or build_runner). JSON is mapped by hand. There is no CI.
- Lints are plain `package:flutter_lints/flutter.yaml` (`flutter_lints` is a dev dependency). `analysis_options.yaml` excludes `build/`, `android/`, `ios/`.
- Test helpers: `test/helpers/pump_app.dart` (`tester.pumpApp(widget, blocs: ...)`, ScreenUtil 393x873 + CupertinoApp) and `test/helpers/live_supabase.dart` (`buildLiveClient()`, `signIn(email, password)` for integration tests). Fixtures in `test/fixtures/`. `bloc_test` and `mocktail` are available.

## Required local setup

The Supabase URL and key come from `--dart-define-from-file` and are read in `lib/core/config/env.dart` (`Env.supabaseUrl`, `Env.supabaseAnonKey`). `init()` calls `Env.validate()`, which throws a `StateError` naming the missing keys if you run without the defines.

- `env/example.json` is committed. `env/local.ios.json` (`http://127.0.0.1:55321`) and `env/local.android.json` (`http://10.0.2.2:55321`) are gitignored; put the anon (or publishable) key from `supabase status` in both.
- `.vscode/launch.json` has "WiseFox (iOS local)" and "WiseFox (Android local)" configs that pass the right file.
- Cleartext HTTP to the local stack is allowed in debug builds only: the Android debug manifest (`usesCleartextTraffic`) and iOS `NSAllowsLocalNetworking` in `Info.plist`, which the Runner build phase "Strip Local Networking (non-Debug)" removes from Release and Profile builds.

## Local Supabase

`supabase/migrations/` is the source of truth for the schema. Change the schema only with a new migration (`supabase migration new <name>`), never in Studio. Policies, triggers and RPCs are covered by pgTAP tests in `supabase/tests/`.

```bash
supabase start          # Docker stack; ports are moved to 553xx in supabase/config.toml
supabase status         # URLs and keys
supabase db reset       # re-apply migrations + supabase/seed.sql
supabase test db        # pgTAP tests
supabase db lint
```

- API http://127.0.0.1:55321, Studio http://127.0.0.1:55323, Mailpit http://127.0.0.1:55324 (password-reset OTP emails land here), DB `postgresql://postgres:postgres@127.0.0.1:55322/postgres`.
- Seeded logins, password `password123`: `demo@wisefox.test` (Demo Fox, about six months of incomes/spendings, 3 goals with contributions) and `second@wisefox.test`.
- Email confirmation is off, minimum password length is 8, and the recovery email carries a 6-digit `{{ .Token }}`. Apple/Google providers exist in config but are disabled.

## Architecture

Each feature under `lib/features/{authorization,onboarding,dashboard,profile}/` follows clean architecture: `data/{datasources,models,repositories}`, `domain/{entities,repositories,usecases}`, `presentation/{bloc,screens,widgets}`.

**Bootstrap** (`lib/main.dart`): ensureInitialized → transparent status bar → `ScreenUtil.ensureScreenSize()` → `init()` (`Supabase.initialize`, then DI) → `ScreenUtilInit(393x873)` → `MultiBlocProvider[SessionBloc (..add(SessionStarted())), AuthBloc]` → `WiseFoxApp(onboardingStore:)` (`lib/app.dart`: the `CupertinoApp` with the root `navigatorKey` and the session gate, `home: SplashScreen()`). `DashboardBloc` and `ProfileBloc` are not root blocs; `AuthenticatedShell` creates them per session.

**Error / Either flow.**
- `lib/core/errors/exceptions.dart`: `ServerException({required message})`, `toString() => message`.
- `lib/core/errors/failures.dart`: `const Failure([message])`, Equatable.
- `lib/core/errors/guard.dart`: every datasource method body runs inside `guardRemote(() async { ... })`. It rethrows `ServerException` and maps anything else to `ServerException(friendlyErrorMessage(e))`: GoTrue `AuthException.code` (`invalid_credentials`, `user_already_exists`, `otp_expired`, ...), Postgrest codes (23514 → "Some values are invalid", 42501 → permission denied, PGRST116 → "Not found"; 22023/P0002/55000 pass the RPC's own message through), `StorageException`, network errors ("Can't reach the server..."), and `FormatException`/`TypeError` ("Received unexpected data..."). Message strings live in `ErrorMessages`. Use `friendlyErrorMessage(e)` directly in stream listeners.
- Datasources use a `_uid` getter (throws a "signed out" `ServerException`) instead of `currentUser!`.
- Repositories catch `on ServerException` → `Left(Failure(e.message))`, then a final catch-all → `Left(Failure(friendlyErrorMessage(e)))` or `ErrorMessages.generic`; success is `Right(value)` (fpdart). Void results are `Unit`. Blocs call `result.fold(...)`.
- `UseCase<SuccessType, Params>` (`lib/core/usecases/use_case.dart`) has `Future<Either<Failure, SuccessType>> call(Params)`. Use cases are called like functions, e.g. `useCase(NoParams())`. Dashboard add/update take the entity, delete takes the row id (`String`). Other features use `XParams` classes defined in the use case file. `WatchAuthStatusUseCase` is a plain class returning a `Stream<Either<Failure, AuthStatus>>`.

**DI** (`lib/dependency_injection.dart`, global `di = GetIt.instance`). `init()` validates `Env`, calls `Supabase.initialize` and registers `Supabase.instance.client` as a lazy singleton. `init(client: someClient)` skips both and registers that client instead (used by `test/di_smoke_test.dart` and `test/integration/home_totals_test.dart`; call `di.reset()` between tests). `ContributionsCubit` is a factory (one per goal detail screen, created by `SavingDetailScreen.route`). Every use case is registered even when no bloc uses it yet; `test/di_smoke_test.dart` resolves each type, so add new registrations there too. To add a use case or feature:
1. `registerLazySingleton<XRemoteDataSource>(() => XRemoteDataSourceImpl(supabaseClient: di()))`
2. `registerLazySingleton<XRepository>(() => XRepositoryImpl(remoteDataSource: di()))`
3. `registerLazySingleton(() => SomeUseCase(repository: di()))`
4. Add the use case as a named param in the bloc's `registerFactory(...)`, and add an `on<Event>` handler in the bloc.
5. Provide a new bloc where its lifetime belongs: app-wide in `main.dart`, per session in `AuthenticatedShell`.

Blocs are registered as factories. `SessionBloc` and `AuthBloc` are created once in the root provider; `DashboardBloc` and `ProfileBloc` are created by `AuthenticatedShell` and closed with it on sign-out. Use `context.read<XBloc>()`. Calling `di<XBloc>()` creates a separate, disconnected bloc. `OnboardingStore` (`features/onboarding/data/onboarding_store.dart`, shared_preferences key `onboarding_seen`; `InMemoryOnboardingStore` for tests) is a lazy singleton.

**State shape.** Each feature bloc has one Equatable state with `copyWith`, not a family of state subclasses. Fetches and changes are separate:
- Fetch events (`DashboardStarted`/`DashboardRefreshed`, `ProfileStarted`/`ProfileRefreshed`) share one handler with `droppable()`, so a second fetch while loading is dropped. They set `status` (`initial, loading, ready, failure`) and `loadError` and never emit an action. A failed refresh keeps the data.
- Changes (`DashboardMutationEvent`, `ProfileMutationEvent`, every `AuthEvent`) share one handler with `sequential()`. Each emits a one-shot `action` with an increasing `id`: first `pending`, then a result (success, or failure with `failure.displayMessage`, which turns blank or `Instance of ...` messages into `Failure.genericMessage`; fetch `loadError`s use it too). Listeners use `listenWhen` on the action id (`DashboardFeedbackListener.shouldListen`, `ProfileState.actionChanged`, `AuthState.actionChanged`).
- `DashboardState` holds `user, incomes, spendings, savings` (incomes/spendings newest first, savings by deadline) plus computed `totalBalance`, `totalIncome`, `totalSpending`, `totalSaved`, `monthIncome`/`monthSpending` (`monthIncomeAt(now)` for tests), `recentIncomes(n)`, `recentSpendings(n)`. `hasData` is `user != null`. A change patches only its own list with the row the server returned; nothing refetches. Fetches and changes run in separate handlers, so a fetch counts the changes applied while it was in flight: if any landed, its snapshot is stale and it fetches again (up to 3 tries, then it keeps the patched lists). `UserUpdated(user)` replaces only the user and is ignored before the first load, but a fetch that was in flight during one keeps the newer user. Delete events take `id`.
- `ProfileState{status, profile, loadError, action{kind, operation}}`. Sign-out and account deletion emit a fresh state. `ProfileState.profileChanged` fires for a new non-null profile.
- `AuthState{pending, action, signUpResult}`. AuthBloc never navigates. `RecoveryCodeSubmitted` verifies the code and saves the password in one handler (a retry after a failed save skips the used code).
- Screens use `buildWhen`/`BlocSelector` on the fields they show. Builders show fetch progress and errors inline (spinner, error + Retry); they never open dialogs for fetches.

**Feedback.** `DashboardFeedbackListener` and `ProfileFeedbackListener` are mounted once, in `AuthenticatedShellView`, above the tabs; screens add no dialog listeners for those blocs. Auth screens each listen to `AuthBloc` filtered by `AuthOperation`. `closeRoute(context)` (profile widgets) closes only that screen's route even when a dialog is on top.

**UI-state pattern** (`lib/core/utilities/dialog_helpers.dart`). Modal dialogs are for changes only. `showLoading(context, title)` pushes a non-dismissible dialog on the root navigator and remembers its route (a second call replaces it). `closeDialog` removes only that route and does nothing if none is shown, so it can never pop a page. `showSuccess`/`showError(..., onPressed:)` close the loading dialog first. Also `showConfirm` (→ `bool`), `showActionSheet<T>` with `SheetAction<T>` records, and `showToast` (`Toast`, root overlay, one at a time, 2.5 s). In widget tests, a visible loading spinner never settles: use `pump(Duration)` instead of `pumpAndSettle`.

**Session and navigation** (`lib/app.dart`). Imperative `Navigator` with `CupertinoPageRoute`; no router.
- `SessionBloc` (`features/authorization/presentation/bloc/`) maps `authStateChanges` to `SessionStatus {unknown, authenticated, unauthenticated, recovering}`. Token refresh and `userUpdated` don't change the status. Password reset is two screens: `ResetPasswordScreen` sends the code and pushes `VerifyResetCodeScreen(email:)` (code + new password twice, resend with a 30 s cooldown). A verified recovery code moves to `recovering` until `RecoveryFinished` (sent by `VerifyResetCodeScreen` only after the new password is saved), which lands on `authenticated`. Leaving either reset screen before that sends `RecoveryAbandoned` (a no-op unless still recovering): the status moves to `unauthenticated` and the recovery session is signed out (`SignOutUseCase`), so a verified code alone never opens the app. `justSignedUp` drives the welcome toast (`SignUpCompleted` → `WelcomeShown`).
- Only the gate navigates, from a `BlocListener<SessionBloc>` in `CupertinoApp.builder` with `listenWhen: SessionState.statusChanged` (plus a post-frame check for a status resolved before the first frame). Every move is `pushAndRemoveUntil(..., (_) => false)` on the root navigator: `authenticated` → `AuthenticatedShell`; `unauthenticated` from the splash → Onboarding if `onboarding_seen` is unset, else SignIn; `unauthenticated` after a session (sign-out, deletion, expiry) → always SignIn; `recovering` → `unauthenticated` (reset abandoned) → stay, since the reset screens sit above Sign In; `recovering` and `unknown` → stay. The splash has no timer.
- The gate also listens to `AuthBloc` and sends `SignUpCompleted` for a session-opening sign-up, because the Sign Up screen is usually gone by then.
- Signed out: Onboarding (Skip/Finish → `markSeen` + `pushReplacement(SignIn)`) and SignIn → push SignUp / ResetPassword (→ VerifyResetCode). Sign-up that needs email confirmation shows "Check your inbox" (`SignUpScreen.checkInboxMessage(email)`, never the user id) and returns to Sign In. Sign-in, reset and sign-out success never navigate by hand. Profile sign-out asks first (`DialogHelpers.showConfirm`).
- `AuthenticatedShell` (`features/dashboard/presentation/screens/authenticated_shell.dart`) provides fresh `DashboardBloc` + `ProfileBloc`, dispatches `DashboardStarted` + `ProfileStarted`, and wraps `BottomNavBar` in `AuthenticatedShellView` (feedback listeners, profile → `UserUpdated`, welcome toast).
- `BottomNavBar` is a `CupertinoTabScaffold` with a `CupertinoTabController` and one `CupertinoTabView` per tab (`AppTab {home, transactions, statistics, savings}`), so pushed screens keep the tab bar; re-tapping the open tab pops it to its root. `switchTab(context, AppTab.x)` (via the `TabSwitcher` inherited widget) changes tabs; Home's "See all" links use it. Profile is pushed inside the Home tab and reads the shell's `ProfileBloc`; dialogs and toasts use the root navigator/overlay.

**Supabase.**
- Dashboard and profile queries are scoped by the session uid (`_uid`). Profile updates filter on `id = uid` and return the updated row (`.update().eq('id', uid).select(ProfileModel.columns).single()`), so no refetch is needed. Password changes call `auth.updateUser` (auth `updatePassword` / profile `updatePassword`); `reauthenticate` re-signs in with `signInWithPassword`.
- Dashboard datasource: `getDashboardData` loads the profile and the three lists with `Future.wait`. Incomes/spendings are ordered by `date` desc, savings by `deadline` asc. Add and update use `.select().single()` and return the saved row. Delete is `.delete().eq('id').eq('user_id').select('id')` and throws "Not found" when nothing matched. `getContributions(savingId)` and `addContribution(...)` (RPC) return contributions / the updated goal.
- Auth datasource: `signUp` returns `SignUpResult{userId, needsEmailConfirmation}` and treats empty `identities` as a duplicate. Password reset is an OTP flow: `requestPasswordReset` → `verifyRecoveryOtp(email, token)` (`OtpType.recovery`) → `updatePassword`. `authStateChanges()` maps to `AuthStatus`.
- Profile datasource: `uploadAvatar(bytes, contentType)` (jpeg/png/webp → `avatars/<uid>/avatar.<ext>`, deletes other files in the folder), `removeAvatar`, `avatarPublicUrl(path, version:)` for cache-busting, `deleteAccount` (remove avatar files → `rpc('delete_my_account')` → sign out).
- Tables (see `supabase/migrations/`; every table has RLS with own-row policies):
  - `profiles`: `id` (= auth uid), `email`, `first_name`, `last_name`, `avatar_path`, `currency` (default `'PKR'`). The row is created by the `on_auth_user_created` trigger from `raw_user_meta_data`; sign-up only calls `auth.signUp(data: {first_name, last_name})`. Clients can select and update only `first_name`, `last_name`, `avatar_path`, `currency`.
  - `incomes`: `id, user_id, type, amount, description` (nullable, not yet used by the app), `date`
  - `spendings`: `id, user_id, category, description, amount, date`
  - `savings`: `id, user_id, category, description, total_amount, saved_amount, deadline`. Clients cannot change `saved_amount` directly (42501); use the `add_saving_contribution(p_saving_id, p_amount, p_date, p_note)` RPC, which also appends to `saving_contributions` (append-only for clients). A client insert with `saved_amount > 0` also writes an "Opening deposit" contribution (trigger `savings_record_opening_deposit`, API roles only), so a goal's history adds up to its balance.
  - `user_id` defaults to `auth.uid()`. Category check constraints use the title-case display strings. RPC `delete_my_account()` deletes the caller; it raises `55000` while the caller still has files under `avatars/<uid>/`, so the app must remove that folder through the Storage API first. Storage bucket `avatars` (public, 2 MB, jpeg/png/webp), path `<uid>/...`.
- Update and delete filter on both `id` and `user_id`. Inserts let the DB generate `id`, so `SavingEntity.id` is nullable.
- Columns are snake_case and are mapped by hand. Read with `XModel.fromSupabase(row)`; write with `model.toInsertJson()` / `model.toUpdateJson()`, which never send `id` or `user_id` (the savings `toUpdateJson` also leaves out `saved_amount`). `SavingContributionModel.toRpcParams()` builds the RPC params.
- Use the helpers in `lib/core/utilities/parse.dart`, never `double.tryParse(row[...])` or `DateTime.parse`: `parseAmount(dynamic)` (num, string or null → `0.0` fallback), `parseDate` / `parseRequiredDate` (local time; date-only strings become local midnight; bad values throw `FormatException`), `toDbTimestamp(dt)` (UTC ISO 8601, for `incomes.date` / `spendings.date`) and `toDbDate(dt)` (`yyyy-MM-dd`, for `savings.deadline` only).
- Enums are stored as title-case strings ("Pocket Money", "Electronic Gadget") that must match the migrations' check constraints exactly. Each enum has extension mappers in its entity file: `x.label` (display), `x.toSupabase()` and the static `XMapper.fromSupabase(s)`; unknown or null values read as `other`. A unit test covers every value.
- `resetPasswordForEmail(email)` is called with no `redirectTo` (the recovery email carries a 6-digit code). There is no deep-link or URL-scheme config on either platform.

**Entities.** `lib/core/common/entities/user_entity.dart` defines `UserEntity` (Equatable, all fields nullable, including `avatarPath` and `currency`) with `fullName`, which joins the non-empty trimmed names and is `''` when both are missing. `AuthEntity`, `ProfileEntity` (adds `updatedAt`) and the dashboard `UserModel` extend it. Dashboard entities (`IncomeEntity` with nullable `description`, `SpendingEntity`, `SavingEntity` with `deadline`, `SavingContributionEntity`) are Equatable with const constructors, `copyWith` and a nullable `id`. `DashboardEntity` computes `userName` (= `user.fullName`), `totalIncome`, `totalSpending`, `totalBalance` (income minus spending; savings are excluded) and `totalSaved`.

## UI conventions

- Use `CupertinoApp`, `CupertinoPageScaffold` and `CupertinoButton`. Import `material.dart` only for `Colors`, `kToolbarHeight`, `LinearProgressIndicator` and similar. There is no dark mode. The only theme setting is the font `Plus Jakarta Sans`.
- Size with flutter_screenutil against a 393x873 design: `.w`/`.h` for sizes, `.r` for radius, padding and square things (avatars, icon circles), `.sp` for fonts. Top spacing is typically `(kToolbarHeight * 0.75).h`. Wrap amounts and other unbounded text in `FittedBox(fit: BoxFit.scaleDown)` or ellipsize it, so long values shrink instead of overflowing.
- Fonts: only the regular file and an ExtraBold file mapped to weight 700 are bundled, so any weight from w600 up (used widely) renders as ExtraBold.
- Colors: `AppColors` (`lib/core/utilities/app_colors.dart`) uses static getters, not consts, so its colors cannot go in `const` widgets. Common ones: `eggWhite` (scaffold bg), `purple` #B87CD2, `darkBlue` #42307D, `lightGreen`, `lightBlack`. The same hex values also appear inline in many places.
- Shared widgets in `lib/core/common/widgets/`:
  - `BackgroundGradient`: the backdrop for splash, auth and profile.
  - `RoundedGradientButton(title, onPressed)`
  - `CustomTextField` (profile/dashboard forms) and auth's `RoundedTextField` (`features/authorization/presentation/widgets/`): `FormField`s that must sit inside a `Form` with a `GlobalKey<FormState>`. Both take their starting value from the controller and follow every change to it (typed, `controller.text = ...`, `clear()`), so prefilled fields validate without edits; without a controller `CustomTextField` owns one. Options: `obscureText` + `showObscureToggle` (built-in eye button, key `obscure-toggle`; on by default in `RoundedTextField`, off in `CustomTextField`), `textInputAction`, `inputFormatters`, `autofillHints`, `onSubmitted`, `keyboardType`, `prefixIcon` (`CupertinoIcons.person` for names; `RoundedTextField.icon` is an SVG path). Validation errors also turn the border red. Both eye toggles are announced "Show password"/"Hide password". `CustomTextField` announces the field by its `title`; `RoundedTextField` uses its `hintText` as the label once the field has text (the placeholder covers the empty case).
  - `EmptyState(title, icon | asset, message, action | actionLabel + onAction)` for empty lists.
  - `ErrorRetry(message, onRetry)` for inline fetch errors (never a dialog).
  - `BackChevronButton({onPressed, padding, color})`: the white `CupertinoIcons.back` on gradient screens, announced as "Back"; defaults to `Navigator.maybePop`. Used by Profile, Edit Profile, Change Password, Reset Password and Verify Reset Code. Profile's sign-out is `CupertinoIcons.square_arrow_left`, labeled "Sign out".
  - `UserAvatar(firstName, avatarUrl, size: 48.r)`: the network image, else the uppercase first initial, else `?` (`UserAvatar.initialOf`). Nothing passes `avatarUrl` yet: `avatarPath` is a storage path; build the URL with `avatarPublicUrl` when avatars land (Phase 6).
- Other widgets: the dashboard has `GradientCard` and `GradientSegmentedControl`. `DarkBackgroundGradient` is unused.
- Validators live in `lib/core/utilities/validators.dart` (static, each returning `String?`): `validateName` (any script, 2-100 chars), `validateEmail` (`+` aliases, long TLDs), `validatePassword` (8-72 chars, never trimmed), `validateConfirmPassword`, `validateAmount` (> 0, at most 2 decimals, below 1e12), `validateDescription` (1-120 chars) and `validateSavedAmount(saved, total)`. Never `.trim()` a password.
- Assets: SVGs in `assets/icons/` (`SvgPicture.asset`) and PNGs in `assets/images/`. Always reference them through `AppAssets` (`lib/core/utilities/app_assets.dart`, `static const` paths plus `icons`/`images`/`all` lists); `test/core/utilities/asset_paths_test.dart` fails when a constant points at a missing file or a file in those folders has no constant, so add both together.
- Category icons: `x.categoryIcon` on `IncomeType`, `SpendingCategory` and `SavingsCategory` (`features/dashboard/presentation/utils/category_icons.dart`) returns a `CategoryIcon` (an `AppAssets` SVG or a `CupertinoIcons` glyph); draw it with `.build(size:, color:)`.
- Money and dates go through `lib/core/utilities/formatters.dart`, never string interpolation or `DateTime.toString()`:
  - `formatMoney(amount, currency: user.currency ?? 'PKR', signed: false)` → `Rs. 1,500`, `Rs. 1,500.50`, `-Rs. 250`, `+Rs. 250` (signed), `$12.50`; symbols in `currencySymbols`, unknown codes print as `CODE `. From 1e15 up (no cent precision left in a double) amounts round to whole units and are grouped by hand, so huge sums never saturate.
  - `shortDate(dt)` → `12 Mar 2026` (local).
  - `relativeTime(dt, now:)` → `Just now`, `5m ago`, `3h ago`, `Yesterday`, `4 days ago`, else `shortDate`.
- Feature flags: `AppFeatures` (`lib/core/config/features.dart`). `socialLogin` is `false`, so `SocialRow` renders nothing (the Apple/Google/Microsoft buttons are not wired).
- Profile, Home, Transactions and Savings add widget keys for tests (`home-total-balance`, `home-income-<id>`, `home-spending-<id>`, `transaction-amount`, `transaction-category-<enum name>`, `transaction-save`, `saving-add-money`, `saving-withdraw`, `contribution-amount`, `saving-detail-saved`, `greeting-sun`/`greeting-moon`, `profile-sign-out`, `current-password-field`, ...); grep the screen before writing a finder.

## Known gaps / gotchas

**Data layer**
- `FetchIncomeUseCase`, `FetchSavingsUseCase` and `FetchSpendingsUseCase` are registered but unused (the dashboard fetch loads all three lists). `FetchContributionsUseCase` backs `ContributionsCubit`.
- Local stack: right after sign-in (typically after PostgREST has sat idle), PostgREST sometimes rejects the brand-new token with PGRST303 "JWT issued at future" (it allows 30 s of skew against a clock that lags after idling). `guardRemote` retries that code up to twice, `jwtSkewRetryDelay` (1 s) apart; PostgREST rejects it before running SQL, so writes are safe to retry. Tests set the delay to `Duration.zero`.

**Dashboard UI**
- Home is live: an all-time Total Balance, this month's income and spending, total saved, the 5 newest incomes (or an `EmptyState`), "Recent spendings" (the 3 newest, or an `EmptyState`), a time-of-day greeting (`greetingFor`, `isDaytime`), inline `ErrorRetry` and pull-to-refresh, inside a `SafeArea(bottom: false)`. `HomeScreen(clock:)` fixes "now" in tests. The header and the carousel sit in a `MinuteTicker` (rebuilds every minute and on `AppLifecycleState.resumed`), so the greeting and relative times stay current. The expense chart section is an `EmptyState` placeholder (`home-chart-placeholder`) until Phase 5. The incomes "See all" opens Transactions on Income; the spendings one (`home-spendings-see-all`) opens it on Spendings.
- Transactions tab (`MainTransactionsScreen`) reads the state's lists, newest first, with Income/Spendings segments, period chips (`TransactionPeriod` in `presentation/utils/transaction_period.dart`: This month (default), Last month, Last 3 months = this calendar month plus the two before, This year, All), a count + total header, pull-to-refresh, inline Retry and empty states. "+" (`transactions-add`) and tapping a card open `TransactionFormSheet.showIncome`/`showSpending` (`widgets/transaction_form_sheet.dart`), which pops the entry (keeping `id` when editing) and never dispatches; the screen sends Add/Update (nothing for an unchanged edit). Long-press offers Edit/Delete; Delete asks `showConfirm` first. Cards: `IncomeCard`/`SpendingsCard(entity, currency, onTap, onLongPress)`, keys `transaction-income-<id>` / `transaction-spending-<id>`. `MainTransactionsScreen(clock:, initialKind:)` for tests.
- The selected segment lives in `TransactionsSegmentScope` (`widgets/transactions_segment.dart`, a `ValueNotifier<TransactionKind>` owned by `BottomNavBar`); `showTransactions(context, kind)` sets it and calls `switchTab`.
- Form sheets (`TransactionFormSheet`, `SavingsBottomSheet`, `ContributionSheet`) are `MediaQuery.sizeOf(context).height * 0.85` tall, scroll, pad for the keyboard and label amounts with the user's currency symbol (`currencySymbolOf`). Dates default to now with no future dates (savings deadlines: six months out, must be in the future). Every amount field uses `DecimalAmountFormatter` (`presentation/utils/decimal_amount_formatter.dart`). A comma followed by at most 2 digits is the decimal point; thousands commas (`2,500`) are dropped. Each sheet puts the keyboard inset on its outer padding, so the scroll viewport ends above the keyboard. Forms validate on submit, then on every change after a failed submit. Money caps are compared in cents (`ContributionSheet.exceedsMax`, `SavingDetailScreen.remainingOf`).
- Savings tab: header with total saved, "of X across N goals" and overall progress; Active and Completed sections (each by deadline); pull-to-refresh; empty state. `SavingsCard` shows "Due 12 Mar 2027 · 143 days left", "Due today" or "Overdue" (light red), a Completed badge, and a progress bar safe at a zero total. Tapping a goal (`savings-goal-<id>`) pushes `SavingDetailScreen` inside the Savings tab: saved/progress/remaining/suggested per month, history from `ContributionsCubit` (loading, empty, Retry), Add money (capped at what is left) and Withdraw (capped at the saved amount) via `ContributionSheet` → `SavingContributed` (negative for a withdrawal), Edit (`UpdateSavingRequested`, saved amount read-only) and Delete (confirmed; the screen closes once the goal leaves the state). The history reloads after a successful contribution to that goal. The RPC still rejects an overdraw from a stale screen with its own message ("Withdrawal of X exceeds the saved amount of Y").
- The only `'Rs. ...'` literals and raw `'assets/...'` paths left in `lib/` are the Phase 5 mock widgets: `ExpenseChart`, `IncomesChart`, `MonthlyRateCard` and `StatisticsScreen`.
- `ExpenseChart`'s fixed row overflows at the test font's width. Home no longer renders it, so Home widget tests fail on any overflow; the shell, dashboard-screen and device tests still filter overflow reports for the Statistics tab.

**Profile**
- The Settings tile and the EditProfile camera button only show a "coming soon" toast (avatar, currency and account-deletion events exist in `ProfileBloc` but have no UI; Phase 6).

**Platform**
- Android release builds are signed with the debug key.
- `core-splashscreen` backs the v31 `LaunchTheme` (`Theme.SplashScreen`), but MainActivity never calls `installSplashScreen()`.
- Neither platform locks orientation: Android has no `screenOrientation`, and iOS/iPad allow landscape. The UI is designed for portrait only.
