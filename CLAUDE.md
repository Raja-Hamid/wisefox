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
flutter test -t integration --run-skipped --dart-define-from-file=env/local.ios.json   # live smoke tests against local Supabase
```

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

**Bootstrap** (`lib/main.dart`): ensureInitialized → transparent status bar → `ScreenUtil.ensureScreenSize()` → `init()` (`Supabase.initialize`, then DI) → `ScreenUtilInit(393x873)` → `MultiBlocProvider[AuthBloc, DashboardBloc, ProfileBloc]` → `CupertinoApp(home: SplashScreen())`.

**Error / Either flow.** The file names are swapped:
- `lib/core/errors/exceptions.dart` defines `Failure(message)`.
- `lib/core/errors/failures.dart` defines `ServerException({required message}) implements Exception`, with no `toString` override.
- Datasources throw `ServerException`. Repositories catch `on ServerException` and return `Left(Failure(e.message))` or `Right(value)` (fpdart). Blocs call `result.fold(...)`. Auth and profile datasources wrap every call in try/catch. The dashboard datasource does not (see gotchas).
- `UseCase<SuccessType, Params>` (`lib/core/usecases/use_case.dart`) has `Future<Either<Failure, SuccessType>> call(Params)`. Use cases are called like functions, e.g. `useCase(NoParams())`. Most take the entity as Params. Auth uses `SignInParams` / `SignUpParams`.

**DI** (`lib/dependency_injection.dart`, global `di = GetIt.instance`). `init()` registers `Supabase.instance.client` as a lazy singleton. To add a use case or feature:
1. `registerLazySingleton<XRemoteDataSource>(() => XRemoteDataSourceImpl(supabaseClient: di()))`
2. `registerLazySingleton<XRepository>(() => XRepositoryImpl(remoteDataSource: di()))`
3. `registerLazySingleton(() => SomeUseCase(repository: di()))`
4. Add the use case as a named param in the bloc's `registerFactory(...)`, and add an `on<Event>` handler in the bloc.
5. For a new bloc, add it to the root `MultiBlocProvider` in `main.dart`.

Blocs are registered as factories but created once in the root provider, so each one is a single app-wide instance. Use `context.read<XBloc>()`. Calling `di<XBloc>()` creates a separate, disconnected bloc.

**Screen-type state filtering.** One bloc serves many screens, so most states carry an enum tag, and each screen's `listenWhen` filters on its own tag:
- `AuthScreenType { signIn, signUp, resetPassword }`
- `DashboardScreenType { home, mainTransactions, savings, statistics }`. `statistics` is never emitted. Fetch/Add Incomes and Spendings all share `mainTransactions`, but nothing listens for that tag.
- `ProfileScreenType { profile, editProfile, changePassword, settings }`. `settings` is unused.
- `DashboardSuccess<T>` is generic, so you also have to type-check the payload, e.g. `state is DashboardSuccess<List<SavingEntity>>`. Add handlers emit `DashboardSuccess<String>` (a message) and nothing re-fetches.
- No screen uses `buildWhen`. Every builder sees every state from every screen of that bloc, which causes several of the bugs below.

**UI-state pattern** (`lib/core/utilities/dialog_helpers.dart`). In a listener: Loading → `DialogHelpers.showLoading(context, title)`, Failure → `showError`, Success → `showSuccess(..., onPressed:)` or `closeDialog`. `showSuccess` and `showError` call `closeDialog` first, which pops the root navigator if it can. If no loading dialog is open, that pops a real route.

**Navigation / auth flow.** Navigation is imperative `Navigator.push` with `CupertinoPageRoute`. There are no named routes and no router.
- Splash (700 ms, the only `MaterialPageRoute`) → Onboarding → SignIn ↔ SignUp / ResetPassword. Every step uses `push`, so the user can swipe back. ResetPassword success calls `pushAndRemoveUntil(SignInScreen)`.
- Sign-in success calls `pushAndRemoveUntil(BottomNavBar)` with `rootNavigator: true`.
- `BottomNavBar` (`features/dashboard/presentation/widgets/bottom_nav_bar.dart`) is a `CupertinoTabScaffold` with tabs Home, MainTransactions, Statistics and Savings. The tabs have no `CupertinoTabView`, so every push covers the tab bar. Home's "See all" buttons push separate MainTransactions and Statistics instances.
- Profile is pushed from the Home avatar. Sign-out calls `pushAndRemoveUntil(SignInScreen)` through `Navigator.of(context)`, not the root navigator. This works only because there is no tab navigator.
- There is no session restore at startup (no `currentSession`, no `onAuthStateChange`). Every launch goes through onboarding and sign-in.

**Supabase.**
- Dashboard queries and the profile fetch are scoped by `auth.currentUser!.id`, which crashes without a session. Profile `updateProfile` filters on `'${entity.id}'`, so the entity must come from a prior `ProfileLoaded`. `updatePassword` calls `auth.updateUser`.
- Tables (see `supabase/migrations/`; every table has RLS with own-row policies):
  - `profiles`: `id` (= auth uid), `email`, `first_name`, `last_name`, `avatar_path`, `currency` (default `'PKR'`). The row is created by the `on_auth_user_created` trigger from `raw_user_meta_data`; sign-up only calls `auth.signUp(data: {first_name, last_name})`. Clients can select and update only `first_name`, `last_name`, `avatar_path`, `currency`.
  - `incomes`: `id, user_id, type, amount, description` (nullable, not yet used by the app), `date`
  - `spendings`: `id, user_id, category, description, amount, date`
  - `savings`: `id, user_id, category, description, total_amount, saved_amount, deadline`. Clients cannot change `saved_amount` directly (42501); use the `add_saving_contribution(p_saving_id, p_amount, p_date, p_note)` RPC, which also appends to `saving_contributions` (append-only for clients).
  - `user_id` defaults to `auth.uid()`. Category check constraints use the title-case display strings. RPC `delete_my_account()` deletes the caller; it raises `55000` while the caller still has files under `avatars/<uid>/`, so the app must remove that folder through the Storage API first. Storage bucket `avatars` (public, 2 MB, jpeg/png/webp), path `<uid>/...`.
- Update and delete filter on both `id` and `user_id`. Inserts let the DB generate `id`, so `SavingEntity.id` is nullable.
- Columns are snake_case and are mapped by hand in `XModel.fromSupabase`. Insert and update maps are built inline in the datasource; there is no `toJson`.
- Enums are stored as title-case strings ("Pocket Money", "Electronic Gadget") through extension mappers in the entity files: `x.toSupabase()` and the static `XMapper.fromSupabase(s)`. Savings also has a `label` getter for display, a third string form next to `.name`.
- `resetPasswordForEmail(email)` is called with no `redirectTo`. There is no deep-link or URL-scheme config on either platform.

**Entities.** `lib/core/common/entities/user_entity.dart` defines `UserEntity` (Equatable, all fields nullable). `AuthEntity`, `ProfileEntity` and the dashboard `UserModel` extend it. `DashboardEntity` computes `userName`, `totalIncome`, `totalSpending` and `totalBalance` (income minus spending; savings are excluded).

## UI conventions

- Use `CupertinoApp`, `CupertinoPageScaffold` and `CupertinoButton`. Import `material.dart` only for `Colors`, `kToolbarHeight`, `LinearProgressIndicator` and similar. There is no dark mode. The only theme setting is the font `Plus Jakarta Sans`.
- Size with flutter_screenutil against a 393x873 design: `.w`/`.h` for sizes, `.r` for radius and padding, `.sp` for fonts. Top spacing is typically `(kToolbarHeight * 0.75).h`. Onboarding, splash and parts of auth still use raw numbers.
- Fonts: only the regular file and an ExtraBold file mapped to weight 700 are bundled, so any weight from w600 up (used widely) renders as ExtraBold.
- Colors: `AppColors` (`lib/core/utilities/app_colors.dart`) uses static getters, not consts, so its colors cannot go in `const` widgets. Common ones: `eggWhite` (scaffold bg), `purple` #B87CD2, `darkBlue` #42307D, `lightGreen`, `lightBlack`. The same hex values also appear inline in many places.
- Shared widgets in `lib/core/common/widgets/`:
  - `BackgroundGradient`: the backdrop for splash, auth and profile.
  - `RoundedGradientButton(title, onPressed)`
  - `CustomTextField`: a `FormField` that must sit inside a `Form` with a `GlobalKey<FormState>`.
- Other widgets: auth uses its own `RoundedTextField`. The dashboard has `GradientCard` and `GradientSegmentedControl`. `DarkBackgroundGradient` is unused.
- Validators live in `lib/core/utilities/validators.dart` (`validateName/Email/Password/ConfirmPassword`, each returning `String?`). There is no amount validator.
- Assets: SVGs in `assets/icons/` (loaded with `SvgPicture.asset`) and PNGs in `assets/images/`. Paths are hardcoded literals; `AppAssets` is an empty stub.
- Amounts are interpolated doubles with no NumberFormat, and the prefix varies (`Rs. `, `Rs.`, `+`/`-`).

## Known gaps / gotchas

**Data layer**
- The client still reads and writes `savings.duration`, but the column is now `deadline` (rename planned for Phase 1 in `docs/PLAN.md`), so savings fetch/add fail against the new schema until then.
- `IncomeModel.fromSupabase` and `SpendingModel.fromSupabase` assign the raw DB string to the enum field. It compiles (the value is dynamic) but throws a TypeError as soon as a row exists. Use the `*Mapper.fromSupabase` statics instead.
- `SavingModel.fromSupabase` matches on `e.name` ("electronicGadget"), but `addSaving` writes `toSupabase()` ("Electronic Gadget"). Every category therefore reads back as `other`.
- `addIncome`, `addSpending` and all `update*` calls send raw enums and `DateTime`s. Only `addSaving` converts them.
- `double.tryParse(row['amount'])` throws if Postgres returns a `num`.
- The dashboard datasource has no try/catch. Postgrest and type errors escape the `Either`, and the bloc stays in `DashboardLoading`.
- Update and Delete for incomes, spendings and savings have use cases, repository methods and events, but no DI registration and no `on<>` handler. Dispatching one throws a StateError in debug (an assert in `Bloc.add`) and is silently dropped in release. No UI dispatches them.
- The only dashboard events dispatched from the UI are `FetchDashboardDataRequested` (Home `initState`) and `AddSavingRequested` (Savings). Nothing dispatches Fetch/Add Incomes, Fetch/Add Spendings or `FetchSavingsRequested`.

**Dashboard UI**
- HomeScreen's builder checks the raw `state is DashboardSuccess` and calls `state.entity.user` dynamically. A String or List payload from another tab throws NoSuchMethodError. The listener ignores Failure, so the loading dialog stays open. `firstName![0]` crashes on a null or empty name. Home shows the name from DashboardBloc, so it goes stale after a profile edit.
- Savings: the list is always empty because nothing fetches it. The loading and success texts are copy-pasted ("Updating Profile", "Profile updated Successfully"), and every savings success would pop a dialog. After an add, the builder gets `DashboardSuccess<String>`, which empties the list. The total amount is hardcoded.
- `SavingsBottomSheet`: the Deadline field has no validator and is only set in `onDateTimeChanged`. Tapping Done without scrolling the picker leads to `DateTime.parse('')` → FormatException. A non-numeric amount also throws. The Description field uses `validateName`, so it rejects digits.
- `SavingsCard` references `assets/icons/{vehicle,property,education,gadget,other}.svg`, and none of these files exist. It divides `saved/total` without guarding against zero, and shows the raw `DateTime.toString()`.
- MainTransactions, Statistics, the charts and the Home income carousel all use hardcoded data and do not touch DashboardBloc. `TransactionsBottomSheet` is a stub: chips do nothing, controllers are not attached, and Save dispatches nothing. Its income categories also leave out `pocketMoney`.

**Auth**
- `AuthPasswordReset` has no `screenType`, so `listenWhen` filters it out. The loading dialog stays up and the success message is never shown.
- In signIn and signUp, the inner `throw ServerException(...)` sits inside the same try, so the outer catch re-wraps it ("Failed to Sign In: Instance of 'ServerException'"). Other errors show raw text such as `AuthException(...)`.
- The sign-up success dialog shows the raw user UUID.
- Passwords are `.trim()`-ed. The social login row is UI only. The splash screen uses `context` after an `await` without checking `mounted`.

**Profile**
- Editing a second time does nothing: submit requires `ProfileLoaded`, but the state after an update is `ProfileUpdated`. If EditProfile is reopened in that state, its fields are empty and the avatar shows "null".
- ProfileScreen has no `buildWhen`, so it goes blank or shows a spinner on states from other profile screens.
- `CustomTextField` and `RoundedTextField` only see typed text (`onChanged: didChange`, no `initialValue`). Prefilled controllers fail validation until the user edits them.
- ChangePassword: the show/hide toggle has no `setState`, and passwords are visible by default.
- After sign-out, `showSuccess` runs with the context of the screen that was just removed and pops twice.
- The Settings tile and camera button are stubs. TextEditingControllers are never disposed.

**Validators and platform**
- The email regex rejects TLDs longer than 4 characters and `+` aliases. The name regex accepts ASCII letters only.
- Android release builds are signed with the debug key.
- `resetPasswordForEmail` is still the link flow; the backend now sends a 6-digit OTP (no OTP entry screen exists yet).
- `core-splashscreen` backs the v31 `LaunchTheme` (`Theme.SplashScreen`), but MainActivity never calls `installSplashScreen()`.
- Neither platform locks orientation: Android has no `screenOrientation`, and iOS/iPad allow landscape. The UI is designed for portrait only.
