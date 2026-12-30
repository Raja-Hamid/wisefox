# WiseFox — Fix & Completion Plan

## Approach
The work goes bottom-up, so nothing new is built on a broken layer:
1. **Backend.** A local Supabase built only from versioned migrations, so every later step can be checked against a real backend.
2. **Data layer.** Today it crashes on the first real row: the enum TypeError, `double.tryParse(num)`, and errors that escape the `Either`.
3. **State, session and navigation.** The generic `DashboardSuccess<T>` and screen-type pattern causes the blank tabs, stale data and stuck dialogs. It gets replaced once.
4. **Screens and features.** Bug fixes are grouped with feature work in the same files, so each file is opened once.

The clean-architecture layout and the single `DashboardBloc` stay. Structure only changes where it causes bugs. Every phase ends with `flutter analyze` clean, `flutter test` green and a manual check against local Supabase. Commits use your git identity with no AI attribution.

## Decisions needed from you
1. **Backend keys:** **`--dart-define-from-file=env/local.*.json`, read by a committed `lib/core/config/env.dart`. `env/*.json` is gitignored, `env/example.json` is committed, and the missing `app_secrets.dart` is retired.**
2. **State shape:** **one `DashboardBloc` with a single immutable state (status, lists, a one-shot `action`), shared by all tabs.** The alternative is separate Transactions and Savings blocs.
3. **Bloc lifetime:** **`DashboardBloc` and `ProfileBloc` live inside an `AuthenticatedShell`. Signing out disposes them, so the next user never sees old data.**
4. **Password reset:** **a 6-digit emailed code (`verifyOTP(type: recovery)`, then `updateUser`). No deep links needed, and it works with local Mailpit.**
5. **Schema renames:** **`users` becomes `profiles` and `savings.duration` becomes `deadline`.** Categories keep their current display strings ("Pocket Money", "Electronic Gadget") through the existing `*Mapper`.
6. **Savings contributions:** **a `saving_contributions` table plus an atomic `add_saving_contribution` RPC, giving history and Add money / Withdraw. The saved amount entered at creation is the opening balance. After that, `saved_amount` changes only through the RPC.**
7. **Balance:** **Total Balance = income minus spending, all-time. Income and Spending under it are "This month", with a label. Total saved is shown separately.**
8. **Charts:** **add `fl_chart` (bar chart plus a category donut), styled like the existing gradient cards.**
9. **Social login row:** **hidden behind a flag for v1. Google and Apple come with the cloud project; Microsoft is dropped.**
10. **Currency:** **one display currency per user (`profiles.currency`, default PKR, shown as "Rs."), chosen in Settings. No conversion.**
11. **Change password:** **requires the current password, checked with `signInWithPassword` first.**
12. **Email confirmation:** **off locally, on in the cloud with custom SMTP.**
13. **Bundle id:** **`com.zephyro.wisefox`** (replaces `com.example.wisefox`). Please confirm.
14. **Platforms:** **delete the unused `linux/`, `macos/`, `windows/` and `web/` folders. The app is iOS and Android only.**
15. **Dark mode and notifications:** **deferred.** The Sun icon becomes a time-of-day greeting icon.
16. **Avatars bucket:** **anyone can view; only the owner can upload or change.**

## Phase 0 — Local Supabase and project hygiene
**Goal:** `supabase start && supabase db reset` produces the full schema, RLS, triggers, storage and seed data, and the app signs up and signs in against it on the iOS simulator and the Android emulator.

**Tasks**
- **Supabase project:** run `supabase init` and commit `supabase/config.toml`. Settings:
  - `project_id = "wisefox"`
  - `enable_confirmations = false`
  - `minimum_password_length = 8`
  - `[auth.email] otp_length = 6` and `otp_expiry = 3600`
  - `[auth.rate_limit] email_sent = 100` (the default is 2 per hour, which would block testing)
  - a recovery template at `supabase/templates/recovery.html` containing `{{ .Token }}`
  - Mailpit on :55324 (all local ports are moved to 553xx in `config.toml`), seeding enabled
  - Google and Apple blocks disabled, using `env(...)` values
- **Provider secrets:** a gitignored `supabase/.env` and a committed `supabase/.env.example` holding the `SUPABASE_AUTH_EXTERNAL_GOOGLE_*` and `APPLE_*` keys.
- **Migrations** (`supabase migration new`, hand-written):
  - Every table:
    - `id uuid primary key default gen_random_uuid()`
    - `user_id uuid not null default auth.uid() references auth.users on delete cascade`
    - `created_at` and `updated_at`, maintained by a `set_updated_at()` trigger
    - RLS on, with four own-row policies written out in full
    - every foreign-key column indexed
  - `profiles`:
    - Columns: `id` referencing `auth.users` with on-delete cascade, `email`, `first_name`, `last_name`, `avatar_path`, `currency default 'PKR'`.
    - Clients can select and update their own row only.
    - A `handle_new_user()` trigger creates the row from `raw_user_meta_data`. It is `security definer` with `set search_path = ''`, and execute is revoked from public, anon and authenticated.
  - `incomes`:
    - `type` check over the five display strings.
    - `amount numeric(14,2) > 0`, nullable `description`, `date timestamptz`.
    - Index on `(user_id, date desc)`.
  - `spendings`: the same shape, with a `category` check.
  - `savings`:
    - category check, `description`, `total_amount > 0`, `saved_amount >= 0` and no more than the total, `deadline date`
    - index on `(user_id, deadline)`
    - a guard trigger, or a column-level revoke of `update(saved_amount)`, so only the RPC can change `saved_amount` after insert
  - `saving_contributions`:
    - `saving_id uuid references savings on delete cascade`, `user_id`, `amount <> 0` (negative means a withdrawal), `note`, `date`
    - indexes on `(saving_id, date desc)` and on `user_id`
  - `add_saving_contribution(p_saving_id, p_amount, p_date, p_note)`:
    - `security invoker`
    - checks ownership
    - inserts the contribution and updates the saving in one transaction
    - rejects a balance below 0 or above the target
    - returns the updated saving
  - Storage: an `avatars` bucket (public, 2 MB, jpeg/png/webp). Policies on `storage.objects` let a user write only inside a folder named after their own user id.
  - `delete_my_account()`:
    - no parameters
    - `security definer` with `set search_path = ''`
    - refuses (`55000`) while the caller still has files under `avatars/<uid>/`, so a public avatar never outlives the account; the app deletes the folder through the Storage API first
    - `delete from auth.users where id = auth.uid()`
    - only signed-in users may call it (execute revoked from anon, granted to authenticated)
- **Seed** (`supabase/seed.sql`, local only):
  - Insert only into `auth.users` and `auth.identities`. Token columns get `''`, not NULL. Names go in `raw_user_meta_data`.
  - The trigger creates the profiles rows; use `update profiles` for any extras.
  - Users: `demo@wisefox.test` / `password123`, plus a second user for checking that users can't see each other's data.
  - About 6 months of incomes and spendings (made with `generate_series`), and 3 savings goals with contributions.
- **pgTAP** (`supabase/tests/*.sql`):
  - User A cannot select, insert, update or delete user B's rows.
  - The check constraints reject bad values.
  - The sign-up trigger creates the profile.
  - The RPC updates the saved amount and rejects overdraws.
  - A direct `saved_amount` update is rejected.
  - Deleting a user cascades to all child rows.
  - User B cannot write to user A's avatar folder.
- **Minimal client changes, landed with the trigger:**
  - Remove the `from('users').insert` in `AuthRemoteDataSourceImpl.signUp`.
  - Switch `from('users')` to `from('profiles')` in `DashboardRemoteDataSourceImpl.getDashboardData` and in `ProfileRemoteDataSourceImpl` (fetch and update).
  - Without these edits, sign-up leaves an orphaned account.
- **App configuration:**
  - `env.dart` uses `String.fromEnvironment` and throws a clear `StateError` when a value is empty.
  - `env/local.ios.json` (127.0.0.1:55321), `env/local.android.json` (10.0.2.2:55321) and `env/example.json`.
  - `dependency_injection.dart` reads `Env`.
  - `.vscode/launch.json` with the run configs.
  - Local HTTP in debug builds only: a debug Android manifest with `usesCleartextTraffic`, and iOS `NSAllowsLocalNetworking` (stripped from Release and Profile builds by a Runner build phase).
- **Hygiene:**
  - Bundle id (Decision 13) as one isolated commit: Android namespace and applicationId, the `MainActivity` package path, iOS `PRODUCT_BUNDLE_IDENTIFIER`, and the display name and `android:label` set to "WiseFox".
  - Delete the desktop and web folders (Decision 14).
  - `pubspec.yaml`:
    - a real `description`
    - `flutter_lints` moved to `dev_dependencies`
    - add `intl`, `shared_preferences`, `bloc_concurrency`
    - add dev dependencies `bloc_test`, `mocktail`, `integration_test`
  - Test scaffolding: `test/helpers/pump_app.dart` (ScreenUtilInit 393x873 + CupertinoApp + mock blocs) and `test/fixtures/`.
  - Live-test helper: `test/helpers/live_supabase.dart` builds a plain `SupabaseClient` per test user (`autoRefreshToken: false`, in-memory storage) and passes it straight into the datasources. The test runner can't use `Supabase.initialize` because of its plugin dependencies.
  - `dart_test.yaml` defines an `integration` tag.
  - README and CLAUDE.md get a "Local backend" section: start, status, reset, Studio (:55323), Mailpit (:55324), the run commands and the demo login.

**Done when**
- `supabase db reset`, `supabase test db` and `supabase db lint` all pass.
- Studio shows 5 tables with RLS on, the trigger and the `avatars` bucket.
- The app builds with the new id and signs in as the demo user (reaches `BottomNavBar`). The Home dashboard can't render the seeded rows until the Phase 1 model fixes land (enum mapping, `parseAmount`, `duration` → `deadline`), so the dashboard is checked in Phase 1, not here.
- Building needs JDK 21 or newer for Android release builds (`flutter config --jdk-dir=<path>`; Android Studio's bundled Java 25 works) and a full Xcode for iOS. The Android toolchain matches Flutter 3.50.4's app template: Gradle 9.5.0, AGP 9.3.1, Kotlin 2.4.20, `ndkVersion = flutter.ndkVersion`.
- Signing up in the app creates a `profiles` row without any client-side insert.

## Phase 1 — Core and data-layer correctness
**Goal:** every row round-trips exactly, and every backend error comes back as a failure with a readable message.

**Tasks**
- **Errors:**
  - Swap the contents of `exceptions.dart` and `failures.dart` (they are reversed today) in one mechanical commit.
  - `Failure` becomes const and Equatable; `ServerException` gets a `toString`.
  - A new `guardRemote()` in `lib/core/errors/guard.dart` maps:
    - auth error codes, including `invalid_credentials`, `email_not_confirmed`, `user_already_exists`, `weak_password`, `over_email_send_rate_limit`, `otp_expired`
    - database error codes 23514 (bad value), 42501 (permission denied) and PGRST116 (row not found)
    - `StorageException`
    - network errors (socket, `ClientException`, timeouts), shown as "Can't reach the server"
    - `FormatException` and `TypeError`
  - A `_uid` getter replaces every `currentUser!`.
- **Parsing and entities:** `lib/core/utilities/parse.dart` provides:
  - `parseAmount(dynamic)`, accepting a number, a string or null
  - `parseDate`, returning local time
  - `toDbTimestamp` (UTC ISO 8601) for incomes and spendings
  - `toDbDate` (`yyyy-MM-dd`) for `savings.deadline` only

  Entities become Equatable, get `copyWith` and a nullable `id`, Income gains `description`, `duration` becomes `deadline`, and every enum gets a `label` getter. A new `SavingContribution` entity and model are added.
- **Models:**
  - Income and Spending use `*Mapper.fromSupabase`, which fixes the TypeError.
  - Savings uses `SavingsCategoryMapper.fromSupabase`, which fixes "everything reads back as other".
  - New `toInsertJson()` / `toUpdateJson()` replace the inline maps. The savings `toUpdateJson` leaves out `saved_amount`.
  - Profile and User models gain `avatarPath` and `currency`, and stop producing the name "null null".
- **Dashboard datasource:**
  - Wrapped in `guardRemote`.
  - `Future.wait` for the parallel fetch.
  - Lists ordered by date, newest first; savings by deadline.
  - Insert and update use `.select().single()` and return the saved row.
  - Delete uses `.delete().eq('id', id).select().single()`, so deleting a missing or someone else's row gives "Not found" instead of a silent success.
  - New `getContributions` and `addContribution` (the RPC).
- **Auth datasource:**
  - Stop trimming passwords.
  - `signUp` returns `SignUpResult{userId, needsEmailConfirmation}`. It treats `user.identities` being empty as "An account with this email already exists", which is how the cloud reports a duplicate when confirmation is on.
  - Add `requestPasswordReset`, `verifyRecoveryOtp`, `updatePassword`, `reauthenticate` and `authStateChanges`.
  - Remove the fake `'Password Reset Successful'` string.
- **Profile datasource:**
  - Filter on the session uid instead of `'${entity.id}'`.
  - Every update (name, currency, `avatar_path`) uses `.update().eq('id', uid).select().single()` and returns the model, so the extra refetch goes away.
  - Add `uploadAvatar`, `removeAvatar` and `deleteAccount` (delete the avatar folder, call the RPC, sign out).
- **Repositories:** catch `ServerException`, then a final catch-all. Add a use case for each new method.
- **Validators:**
  - The email check accepts `+` aliases and long domain endings.
  - Names accept letters from any language.
  - Passwords need at least 8 characters, with no trimming, in sign-up, reset and change.
  - New checks: `validateAmount` (greater than 0, at most 2 decimals, below a maximum), `validateDescription` (1 to 120 characters) and `validateSavedAmount(saved, total)`.

**Done when**
- Unit tests pass for:
  - reading rows with number or string amounts, a null description and an unknown category
  - the key names written by `toInsertJson`
  - every enum value converting to the database string and back unchanged
  - the `guardRemote` mappings
  - repositories returning success or failure
  - a validator table that includes 7- and 8-character passwords
- `flutter test -t integration --run-skipped -j 1 --dart-define-from-file=env/local.ios.json` passes after a `db reset`:
  - Two users each do full create, read, update and delete.
  - User B gets "Not found" when updating or deleting user A's rows.
  - `saved > total` comes back as a friendly failure.
  - A duplicate sign-up is reported as such.
- Home loads the seeded totals without a TypeError.

## Phase 2 — State, session, navigation and dialogs
**Goal:** no screen can crash, blank out or hang because of another screen's state. Sessions survive restarts, and sign-out is clean.

**Tasks**
- **`DashboardState`:** one Equatable state with `copyWith`. It holds:
  - `status` (initial, loading, ready, failure)
  - `user`, `incomes`, `spendings`, `savings`, `loadError`
  - a one-shot `action{id, kind, message, scope}`
  - computed totals: `totalBalance`, `monthIncome`, `monthSpending`, `totalSaved`, `recentIncomes(n)`, `recentSpendings(n)`
- **`DashboardBloc` handlers:**
  - Started and Refreshed: a second fetch during loading is dropped.
  - Add, Update and Delete for each list, plus `SavingContributed`: these run one at a time, and each patches its list with the row the server returned.
  - `UserUpdated`.
  - Delete `DashboardSuccess<T>`, `DashboardScreenType` and the unused per-list fetch events.
- **`ProfileState`** gets the same shape (`status, profile, action`). This fixes "the second edit does nothing" and the blank or "null" Edit Profile screen. New events: `AvatarChanged`, `CurrencyChanged`, `AccountDeletionRequested`.
- **AuthBloc** keeps only form actions and never navigates. Reset is a single handler (verify the code, then `updatePassword`), so it reports success or failure in one place.
- **SessionBloc** (`features/authorization/presentation/bloc/`):
  - Listens to `authStateChanges` and exposes `unknown`, `authenticated` and `unauthenticated`.
  - Between a verified recovery code and the new password being saved, it reports a `recovering` state.
- **`main.dart`:**
  - A root `navigatorKey`.
  - A root `BlocListener<SessionBloc>` with `listenWhen: (p, c) => p.status != c.status`, so token refreshes, `userUpdated` and the re-check sign-in never rebuild the shell. On `authenticated` it calls `pushAndRemoveUntil(AuthenticatedShell)`.
  - When signed out: Onboarding on first launch only, otherwise SignIn. Sign-out always goes to SignIn.
  - Splash waits for the session to resolve instead of using a timer, which also fixes the `mounted` bug.
  - Remove the manual navigation in sign-in, reset and sign-out, which fixes the double pop and the dead context.
- **Onboarding:** Skip and Finish set the `onboarding_seen` flag and use `pushReplacement`.
- **`AuthenticatedShell`:**
  - Provides `DashboardBloc` and `ProfileBloc` and triggers the first fetch.
  - Holds the single feedback listener.
  - Turns profile changes into `UserUpdated`, so the name on Home never goes stale.
  - Shows the "Account created" welcome as a toast after the shell appears, never on the Sign Up screen.
- **`bottom_nav_bar.dart`:** a `CupertinoTabController` and one `CupertinoTabView` per tab, so pushed screens keep the tab bar. A `switchTab` helper lets "See all" change tabs instead of pushing duplicate screens.
- **`dialog_helpers.dart`:**
  - Remember the loading dialog's route and remove only that route.
  - Use the root navigator.
  - Add `showConfirm` and `showActionSheet`.
  - Rule: fetches show inline spinners; modal dialogs are for changes only.
- **DI:** register every new use case and SessionBloc.

**Done when**
- `bloc_test` covers:
  - Each change patches only its own list and emits a unique `action.id`.
  - A failure keeps the existing data.
  - A second fetch during loading is dropped.
  - Two profile edits in a row both work.
  - No message contains "Instance of".
  - A token refresh or `userUpdated` causes no navigation.
  - A failed recovery `updatePassword` keeps the user on the reset screen.
- A DI smoke test resolves every type.
- Manual checks:
  - Relaunching the app opens on Home.
  - Sign out shows Sign In with one route and no swipe back. Signing in as the second user shows only their data.
  - Switching tabs during a savings add never blanks Home.

## Phase 3 — Fix existing screens and shared UI foundations
**Goal:** every bug in the existing screens is gone, and the shared building blocks for the feature phases exist.

**Tasks**
- **Text fields:**
  - `custom_text_field.dart` and `rounded_text_field.dart` take their starting value from, and stay synced to, the controller, so prefilled fields validate without edits.
  - Add `obscureText`, `textInputAction`, `inputFormatters`, `autofillHints` and an icon option. Name fields get a person icon instead of the email icon.
- **`app_assets.dart`:** constants for every SVG and PNG, plus a category-to-icon map (Car, Property, Savings, Dollar-Circle and Empty-Wallet, falling back to `CupertinoIcons`).
- **`formatters.dart`:** `formatMoney(amount, currency)`, `shortDate` and `relativeTime`. They replace every `'Rs. $x'` and every raw date `toString` on the screens Phase 3 wires (Home, Savings, Profile, the savings sheet's deadline). The mock-data widgets keep theirs until their phase rewrites them: `IncomeCard`, `SpendingsCard` and the sheets' `(Rs.)` labels in Phase 4; `ExpenseChart`, `IncomesChart` and `MonthlyRateCard` in Phase 5.
- **Shared widgets:**
  - `EmptyState` and `ErrorRetry`.
  - `UserAvatar`: shows the image, the first initial, or `?`. Used by Home, `profile_screen.dart` (replaces the crashing `firstName![0]` and `userName!` at about line 150) and `edit_profile_screen.dart`.
- **Auth screens:**
  - Sign-up shows "Check your inbox" when confirmation is required and never shows the UUID.
  - `reset_password_screen.dart` sends the code. A new `verify_reset_code_screen.dart` takes the code plus the new password twice.
  - Onboarding loses its raw 500x500 sizes.
  - The social row is hidden behind a flag.
- **Home:**
  - Rebuilds only the parts that changed.
  - An inline Retry replaces the stuck dialog.
  - Pull-to-refresh.
  - The income carousel shows the 5 most recent, with relative times and an empty state.
  - Time-of-day greeting with a sun or moon icon. The greeting and relative times refresh every minute and on app resume.
  - A `SafeArea` keeps scrolled content out from under the status bar.
  - The hardcoded expense chart is replaced by a placeholder until Phase 5.
- **Profile screens:**
  - Profile builds from `ProfileState`, shows the email, confirms sign-out, and drops the duplicate listener branch.
  - EditProfile prefills from the state, disposes its controllers and loses the empty `onTap`.
  - ChangePassword: obscured by default, with a working show/hide toggle per field; a current-password field and a confirm-match check; clears and closes on success; disposes its controllers.

**Done when**
- Widget tests pass for:
  - a prefilled field validating without edits
  - Home and Profile with an empty first name
  - Home showing Retry on failure and not flashing a spinner during a savings action
  - ChangePassword obscured by default, with the toggle revealing the text
  - EditProfile submitting twice
- `asset_paths_test.dart` checks that every `AppAssets` path exists on disk.
- A reset code arrives in Mailpit and changes the password.

## Phase 4 — Transactions and savings, full create/edit/delete
**Goal:** you can record, correct and remove every money movement, and Home reflects it right away.

**Tasks**
- **Transaction form:** `transactions_bottom_sheet.dart` becomes `transaction_form_sheet.dart`, with `.income` and `.spending` versions that can open pre-filled for editing.
  - Fields:
    - one-choice chips for every category, adding the missing Pocket Money and Other
    - controllers attached and disposed
    - `validateAmount`
    - description required for spendings
    - date defaulting to now, with no future dates
  - The sheet closes with the entry; the screen then sends Add or Update.
- **`main_transactions_screen.dart`:**
  - Real lists from the state, newest first.
  - A period filter (This month by default) with a count and total header.
  - A sliver layout with pull-to-refresh replaces the overflowing grid.
  - Empty states.
  - Tap a card to edit it. Long-press offers Edit and Delete, and Delete asks for confirmation.
  - The 4 unused controllers are removed.
  - Cards take entities and show icons from `AppAssets`; `IncomeCard` and `SpendingsCard` take a numeric amount plus the currency and use `formatMoney`/`shortDate` (today they print `'Rs. $amount'`). Home's "See all" lands here, so the mock incomes go with this task.
- **`savings_bottom_sheet.dart`:**
  - Deadline is required, defaults to six months out, must be in the future, and the picker fills in its starting value (fixes `DateTime.parse('')`).
  - Amount checks, with saved no more than the total.
  - `validateDescription`.
  - Category errors shown inline.
  - Edit mode shows the saved amount read-only (it changes only through contributions).
- **Both sheets:** height `MediaQuery.sizeOf(context).height * 0.85` (no `.h`), and scrolling with keyboard padding so the keyboard never covers fields.
- **Savings screen and cards:**
  - `savings_screen.dart`:
    - The header shows total saved, "of X across N goals" and overall progress, replacing the hardcoded Rs.2,000,000.
    - Separate Active (by deadline) and Completed sections.
    - Correct messages after each savings action.
    - Pull-to-refresh and an empty state.
  - `savings_card.dart`:
    - Progress bar safe when the total is 0.
    - Formatted amounts.
    - "Due 12 Mar 2027 · 143 days left", or "Overdue" in red.
    - A Completed badge.
- **Saving goal detail:**
  - A new `saving_detail_screen.dart` shows progress, the remaining amount, the suggested amount per month and the contribution history, with Add money, Withdraw, Edit and Delete (confirmed).
  - History comes from a `ContributionsCubit` provided inside the Savings tab navigator.
  - `contribution_sheet.dart` closes with `{amount, date, note}`. The detail screen sends `SavingContributed` through the use case, repository and bloc layers, never the database directly.
- **Home:** a "Recent spendings" list (last 3) whose "See all" switches to the Transactions tab.

**Done when**
- Widget tests pass for:
  - transaction form validation: empty, negative, 3 decimals, no category
  - the entry the form returns when adding and when editing
  - the savings sheet's "Done without scrolling" case not throwing
  - delete confirmation sending the Delete event
- Manual checks against local Supabase:
  - Add, edit and delete an income and a spending: Home totals and the carousel update without a restart.
  - Contribute and withdraw: progress moves, and `saving_contributions` rows appear in Studio.
  - An overdraw is rejected with a clear message.

**Status:** done (not yet committed). `flutter analyze` clean, `flutter test` green, the live `-t integration` suite green, and the on-device `session_flow_test`, `transactions_flow_test`, `transactions_savings_flow_test` (the manual checks above, automated: income add/edit/delete with Home's balance and carousel, a spending, Add money / Withdraw with `saving_contributions` rows checked, overdraw refused by the form and by the RPC) and `password_reset_flow_test` pass on the Android emulator. `ContributionsCubit` is registered as a factory in DI. The remaining `'Rs.'` literals are Phase 5's: `expense_chart.dart`, `incomes_chart.dart`, `monthly_rate_card.dart` (and raw asset paths in `statistics_screen.dart`).

**Review fixes (Phase 4):**
- Add money compares in whole cents: `SavingDetailScreen.remainingOf` rounds what is left, and `ContributionSheet.exceedsMax` compares cents, so the exact remainder (150.70 − 100.50 = 50.20) completes a goal.
- The three money forms share one input policy, `DecimalAmountFormatter` (`presentation/utils/decimal_amount_formatter.dart`). One comma with at most 2 digits after it is the decimal point (`12,5`). Thousands commas are dropped (`2,500` → 2500, `1,234,567.89`). Anything else is refused. A comma typed key by key is read as a decimal point, so typing `2,500` gives `2.500` and the "at most 2 decimal places" error; nothing is misread silently.
- The transaction sheet puts the keyboard inset on its outer padding, as the savings and contribution sheets do. The scroll viewport now ends above the keyboard, so a focused Description (tapped, or reached with Next) scrolls into view.
- After the first failed Save, each sheet switches its `Form` to `AutovalidateMode.onUserInteraction`, so a corrected value clears its error right away.
- A goal created with a starting saved amount gets an "Opening deposit" contribution from the `savings_record_opening_deposit` trigger (migration `20261017231542_savings_opening_deposit.sql`, pgTAP `08_opening_deposit_test.sql`), so its history adds up to the balance. The trigger covers API roles only. The seed and other privileged writers keep their own ledger.
- The Transactions summary total and the goal-history amounts are right-aligned (`Align` inside the `Flexible`, around the `FittedBox`).
- On-device tests tap through `tapWhenSteady` (`integration_test/helpers.dart`), which waits for a target to stop moving while the keyboard animates.

## Phase 5 — Statistics with real data
**Goal:** no hardcoded chart data is left anywhere.

**Tasks**
- **`finance_aggregator.dart`** (`lib/features/dashboard/domain/services/`), plain Dart:
  - periods of a week, month or year, with previous and next
  - totals per day, per week of the month, or per month
  - spending by category and income by source, with percentages
  - a period summary: income, spending, net, savings rate, and the largest and smallest expense, each compared with the previous period
- **Charts** (`fl_chart`):
  - `expense_chart.dart`: real bars with labels and a working Week/Month/Year picker (the Year button does nothing today); the unscaled `SizedBox` is removed.
  - `incomes_chart.dart`: top 3 sources plus "+N more", with a working progress bar (`FractionallySizedBox` replaces the zero-size `Container`).
  - New `spending_breakdown_card.dart`: a category donut.
  - `monthly_rate_card.dart`: real values and changes, with the "expended  Rs." text fixed.
  - Every amount in the charts and rate cards goes through `formatMoney` with the user's currency (no `'Rs.'` literals left in `lib/`).
- **`statistics_screen.dart`:**
  - A period picker and a "‹ October 2026 ›" stepper.
  - Sections in order: Overview, then spending chart, by category, income sources, rates.
  - Empty state and pull-to-refresh.
  - The hardcoded `expenses` map is deleted.
- **Home** shows the last 7 days of spending with the same chart, replacing the Phase 3 placeholder (`home-chart-placeholder`); "See all" switches to Statistics. (Changed in review: this calendar week, see Review fixes.)

**Done when**
- `finance_aggregator_test.dart` covers:
  - month and year rollover
  - leap-year February
  - weeks starting on Monday
  - entries near midnight UTC landing on the right local day
  - an empty period and a single entry
  - percentages adding up to 100
  - savings rate with zero income
- A widget test checks the chart draws N bars and the tallest one matches the maximum.
- With seed data, the year view matches a per-month `sum(amount)` query run in Studio.

**Status:** done (not yet committed). `flutter analyze` clean, `flutter test` green (781 passed after the review fixes, 6 skipped: the integration-tagged live tests), the live `-t integration` suite green, and on the Android emulator (AVD Pixel_7a) the new `statistics_flow_test` plus `session_flow_test`, `transactions_flow_test` and `transactions_savings_flow_test` pass, each after a `supabase db reset`. `fl_chart` 1.2.0 is added; the aggregator is plain functions, so DI is unchanged.
- **Year view vs SQL:** the new live test `test/integration/statistics_year_test.dart` checks the aggregator's year buckets against the demo user's rows summed by local month and against `psql` (`date_trunc('month', date at time zone 'Asia/Karachi')`). After a reset on 18 Oct 2026, spendings per month were Apr 19,803 · May 71,060 · Jun 67,777 · Jul 63,264 · Aug 73,521 · Sep 60,765 · Oct 36,133, and incomes May 218,500 · Jun 182,000 · Jul 230,500 · Aug 189,000 · Sep 244,500 · Oct 199,000; the app's buckets match each one. `session_flow_test` also compares the on-device year bars with a `spendings` query.
- **Deviations from the task list:** month buckets are Monday weeks clipped to the month (up to W6); `PeriodSummary` holds `current` and `previous` `PeriodTotals`; the savings rate is a percent and its change is in percentage points; percentages use largest-remainder rounding to 1 dp. The screen's segmented control is the only Week/Month/Year picker (the chart's own pill was dropped in review).
- No `'Rs.'` literals or raw asset paths remain in `lib/`; the overflow filters for the Statistics tab are gone from every test.

**Review fixes (Phase 5):**
- **Partial periods:** a period still running is compared with the same days of the one before (`comparisonRange`: 1 - 18 Oct against 1 - 18 Sep, Monday to today against last Monday to that weekday, a year against the same date; clamped to the previous period's end, and Feb 29 against Feb 28). The cards name the range ("▼ -12% vs 1 - 18 Sep 2026", "1 - 18 Sep 2026: Rs. 500"); past periods still compare with the whole previous one ("vs previous month").
- **Net** is compared as an amount ("▲ +Rs. 56,284 vs previous week", `netDifference`), never as a percent of a negative or sign-flipping figure.
- **Rounding:** period totals and net are whole cents, so `0.3 - 0.1 - 0.2` is a zero net (not red) and never a tiny divisor. `formatChange` caps at ">+999%".
- **Rate cards:** no change row when either side is missing (no more "Previous month: Rs. 500" over "Nothing to compare"); expense values are white, the savings rate green (red when negative); "Lowest expense" changes are neutral; the "–" placeholder is small and grey.
- **Wording:** one style everywhere: "No income in the previous month to compare with", "No expenses in the previous month", "No income in October 2026", "Nothing in October 2026".
- **Stepper:** stops at the oldest entry's period; "Back to this month/week/year" (`stats-current`) returns in one tap; an open tab follows today into a new day, week or month (`MinuteTicker`, resume) unless the user stepped to a past period.
- **One picker:** the chart's "Month ▾" pill (which changed the whole screen) is removed; the segmented control is the only picker.
- **Home's chart** is now this calendar week (Monday to Sunday, "Spent this week") instead of a rolling 7 days, so it matches the Statistics Week view, and its "See all" opens Statistics on the current week (`showStatistics`, `StatisticsPeriodRequest`). This replaces the task list's "last 7 days".
- **Layout:** legend names take the room their amounts leave (`NameAndAmount`, amounts right-aligned); income share bars have the same track length (fixed percent column); "+N more" shows the rest's amount and share.
- **Touch:** empty bars show their "Dec · Rs. 0" tooltip (`allowTouchBarBackDraw`), and an all-zero chart says so under the total.
- **Tests:** the shell test now lays out every Statistics section with data and checks the Week total matches Home's; the year-vs-SQL live test fails with a clear message when the machine's zone can't be told, instead of silently skipping, and no longer re-implements the bucketing; new aggregator tests cover mid-month, month-end clamping, week, year, leap day, first-of-month, cents rounding and `netDifference`.

## Phase 6 — Settings, avatar, account
**Goal:** the Settings tile and the camera button stop being stubs, and in-app account deletion meets the store requirement.

**Tasks**
- **Avatar:**
  - Add `image_picker`.
  - The camera button opens a menu: Take photo, Choose from library, Remove photo. Images are scaled to 512 px wide at 80% quality.
  - Upload to `avatars/<uid>/avatar.jpg` (replacing any existing file) and save `avatar_path`.
  - Display from the public URL with `?v=updated_at` so a new photo isn't hidden by the cache. Show a spinner during upload.
  - Add the camera and photo-library permission texts to `Info.plist`.
- **Settings** (`settings_screen.dart`):
  - Grouped list in the iOS style.
  - Currency picker: PKR, USD, EUR, GBP, AED, SAR, INR. `formatMoney` reads it everywhere.
  - Change password.
  - About and version, via `package_info_plus`.
  - Delete account: an explanation, then typing `DELETE` to confirm. SessionBloc then returns to Sign In.
  - Sign out.
  - Wire up the Settings tile and remove the unused `ProfileScreenType.settings`.

**Done when**
- The avatar appears under `avatars/<uid>/` in Studio.
- Switching to USD changes amounts on all 4 tabs.
- Deleting the account removes the `auth.users` row, every child row and the avatar files (counts checked in Studio).
- A widget test confirms Delete account fires only after the typed confirmation.

**Status:** done (not yet committed). `flutter analyze` clean, `flutter test` green (824 passed, 8 skipped: the integration-tagged live tests), the live `-t integration` suite green (29, including the new `avatar_upload_test` and `account_deletion_test`), and on the Android emulator (AVD Pixel_7a) the new `settings_flow_test` plus `session_flow_test`, `transactions_flow_test`, `transactions_savings_flow_test`, `statistics_flow_test` and `password_reset_flow_test` pass, each after a `supabase db reset`. Added `image_picker` 1.2.4 and `package_info_plus` ^10.2.2; DI registers `AvatarImageSource` (`ImagePickerAvatarSource`, 512 x 512 px / 80%).
- **Avatar in storage:** during `settings_flow_test` a psql watcher on `storage.objects where bucket_id='avatars'` showed `00000000-0000-4000-8000-000000000002/avatar.png` (before the review fixes; now `avatar-<epoch ms>.png`) after the upload and nothing after Remove photo; `profiles.avatar_path` went to `<uid>/avatar.png` and back to null.
- **USD on all 4 tabs:** the same test checks `$` on Home (balance, total saved `$100,000`), Transactions (`$90,000` total and row), Statistics (income `$90,000`, spending) and Savings (`$100,000`), with no `Rs.` on any of them, then switches back to PKR.
- **Deletion counts** (throwaway user signed up in the app, with one income, spending, goal, contribution and avatar file): totals went from users 3 · profiles 3 · incomes 21 · spendings 220 · savings 5 · contributions 12 · 1 avatar object to 2 · 2 · 20 · 219 · 4 · 11 · 0 (the seed's baseline). For its uid every count (`auth.users`, `profiles`, the four child tables, `avatars/<uid>/` objects) is 0 afterwards, and signing in fails with `invalid_credentials`.
- **Typed confirmation:** `settings_screen_test.dart` checks that the delete event fires only after exactly `DELETE` (`delete`, `Delete`, `DELET`, `DELETE `, ` DELETE`, `DELETEE`, `DELETE ACCOUNT` keep it disabled); the device test repeats `delete` and `DELETE `.
- **Deviations from the task list:** the object is `avatars/<uid>/avatar-<epoch ms>.<ext>` (jpeg, png or webp by the picked bytes; a new name per upload since the review fixes) rather than always `avatar.jpg`; other files in the folder are removed after the path is saved. Photo changes show a spinner over the avatar and a toast instead of the loading and success dialogs. `ProfileScreenType.settings` no longer existed, so nothing was removed.
- **Known gaps:** Android `retrieveLostData` is not handled (a photo is lost if the system kills the app while the camera is open); Remove photo has no confirmation.

**Review fixes** (after a review of the uncommitted Phase 6 work; the avatar naming above changed: objects are now `avatars/<uid>/avatar-<epoch ms>.<ext>`, a new name per upload). Re-verified: `flutter analyze` clean, `flutter test` green, `supabase test db` (131 pgTAP checks) passes, the live `-t integration` suite green (29) and `settings_flow_test` passes on the Android emulator after a `supabase db reset`.

| # | Finding | Outcome |
|---|---------|---------|
| 1 | `deleteAccount` left `avatar_path` naming removed files if the RPC failed | Fixed: the path is cleared first, then the folder, then the RPC; a failed RPC leaves a consistent profile and the error dialog shows. `ProfileBloc` reloads the profile after a failed deletion. A sign-out failure after a successful RPC is ignored, so a deleted account is not reported as failed. Unit tests for each failing step. |
| 2 | `uploadAvatar` removed stale files before saving the path, and a failed removal failed the upload | Fixed: upload a new object → save the path (on failure the new object is removed, the old photo untouched) → best-effort cleanup of every other file. Tests for failed save, failed cleanup, failed listing. |
| 3 | Avatar URL versioned by `updated_at`, so name/currency edits re-downloaded the photo | Fixed: unique object name per upload, URL without `?v=`; widget and live tests check a rename keeps the URL. |
| 4 | `_changePhoto` added to a closed bloc after the picker | Fixed: checks `bloc.isClosed`; widget test. |
| 5 | Only `maxWidth` limited | Fixed: 512 x 512 px. |
| 6 | No confirmation after account deletion | Fixed: toast "Your account has been deleted." on the root overlay; widget test. |
| 7 | No tests for avatar replacement or partial failures | Fixed: live test replaces PNG → JPEG → PNG (old object gone, new URL); unit tests for partial failures in both flows. |
| 8 | Image-source test compared constants with themselves | Fixed: verifies the picker call with literal 512/512/80. |
| 9 | RPC overdraw amounts unformatted | Fixed: `contributionFailureMessage` formats them in the user's currency; unit and bloc tests. |
| 10 | Settings headers/footers nearly invisible | Fixed: `sectionTextColor` #6D6D72 (about 5:1); contrast test. |
| 11 | Android keyboard lowercase for DELETE | Fixed: `TextCapitalization.characters` with suggestions on; widget test. |
| 12 | Delete card did not clip scrolling content | Fixed: `Clip.antiAlias`; widget test. |
| 13 | Hard-coded `\n` in intro texts | Fixed on Delete Account and Edit Profile (`introText` constants); widget tests. |
| 14 | Currency change used loading + success alert | Fixed: success closes the loading dialog and shows a toast "Currency set to USD."; widget test, including that the loading dialog closes. |
| 15 | Home balance card overflowed at font scale 1.3 | Fixed; Home test runs at 1.0, 1.3 and 1.5. |
| 16 | Passed checks | Nothing to do. |

Not changed: `_listAvatarFiles` lists only the top level of `avatars/<uid>/` (the app never writes subfolders; a nested object would make `delete_my_account` refuse with 55000 rather than leave files behind).

## Phase 7 — Platform polish and end-to-end test
**Goal:** the app is consistent across devices and has an automated end-to-end check.

**Tasks**
- Portrait lock in `main.dart`, iOS `Info.plist` (iPhone and iPad) and the Android manifest.
- Call `installSplashScreen()` in `MainActivity`, or drop the `core-splashscreen` dependency.
- Bundle the Plus Jakarta Sans Medium, SemiBold and Bold weights, so SemiBold text no longer renders as ExtraBold.
- `AppColors` becomes compile-time constants. Inline hex colours are replaced, and the unused `DarkBackgroundGradient` is deleted.
- ScreenUtil scaling in splash, onboarding and the charts.
- Accessibility labels on icon-only buttons, and tap targets of at least 44 pt.
- App icons generated with `flutter_launcher_icons` (dev) from a PNG export of `assets/icons/Logo.svg`, replacing the default Flutter icon.
- `integration_test/app_flow_test.dart`: sign up, add an income and a spending, check the balance, add a goal and contribute, rename the profile and see it on Home, sign out, sign back in, and check the data is still there.
- `tool/check.sh`: `flutter analyze && flutter test && supabase db reset && supabase test db && flutter test -t integration --run-skipped -j 1 --dart-define-from-file=env/local.ios.json`.
- Update CLAUDE.md to the new architecture and remove the gotchas that are now fixed.

**Done when**
- `tool/check.sh` passes.
- The end-to-end test passes on both the iOS simulator and the Android emulator.
- An iPhone SE and a large Android phone show no overflow stripes, and the sheets stay usable with the keyboard open.
- `flutter build apk --debug` and `flutter build ios --no-codesign` both succeed.

**Status:** done (not yet committed). `tool/check.sh` passes: `flutter analyze` clean, `flutter test` 921 passed / 8 skipped (the integration-tagged live tests; 934 after the review fixes), `supabase test db` PASS, the live `-t integration` suite 29 passed. `flutter build apk --debug` and `flutter build ios --no-codesign` (with the dart-define files) both build. Every device test in `integration_test/` (`app_flow_test`, `session_flow_test`, `transactions_flow_test`, `transactions_savings_flow_test`, `statistics_flow_test`, `settings_flow_test`, `password_reset_flow_test`) passes on the Android emulator (emulator-5554, Pixel_7a) and on the iPhone 18 Pro simulator (iOS 27.0), each after a `supabase db reset`.
- **iOS:** Xcode 27.1. CocoaPods is not needed: Flutter 3.47 uses Swift Package Manager by default and migrated the Runner project, and the app moved to the UIScene lifecycle. Local networking (`NSAllowsLocalNetworking`, Debug only), session storage (shared_preferences) and the fonts work on the simulator.
- **Platform:** portrait lock in `main.dart`, the manifest and `Info.plist` (with `UIRequiresFullScreen` for iPad); `installSplashScreen()` is called and `core-splashscreen` kept; app icons generated with `flutter_launcher_icons` from `assets/launcher/`. Android's lost camera photo is recovered with `retrieveLostData` (beyond the task list).
- **Design:** Medium/SemiBold/Bold bundled next to Regular and ExtraBold (w800); `AppColors` is const with named colors for every former inline hex; `DarkBackgroundGradient` deleted; ScreenUtil in splash, onboarding and the chart bars.
- **Accessibility and small screens:** 44 px tap targets, tab and icon labels, screen-reader taps on cards and chips, `linkPurple` and a darker `darkGrey` for contrast, covered by `test/accessibility_test.dart` at 393x873 and 360x640 (documented contrast exceptions; Android's 48 dp not asserted). A device walk at 720x1280 / density 320 and font scale 1.3, with every sheet and form open under the real keyboard, showed no overflow.
- **Found by the end-to-end test:** Profile's tile card overflowed (up to 28 px, on an offstage route) while Edit Profile or Delete Account above it had the keyboard open, because the tab scaffold shrinks every page in the tab. The tiles now sit in a `SingleChildScrollView`. Edit Profile closes itself after a successful save, so the test goes back once.
- **Small screens on iOS:** a screenshot walk of every screen and sheet (with the real keyboard open) ran on the iPhone 17e, iPhone 17 and iPhone 18 Pro Max simulators with no overflow (on the 17e the last few screenshots were not saved, but the log shows those screens rendered without overflow). On a fresh simulator, check `com.apple.keyboard.preferences AutomaticMinimizationEnabled` is false first, or the software keyboard may not appear.
- **Not run:** no iPad or large-screen Android device (see the portrait caveat below), and no real rotation (this Xcode's simulator is headless and `simctl` cannot rotate).

**Review fixes** (after the Phase 7 review; uncommitted). `tool/check.sh` passes again (`flutter test` 934 passed / 8 skipped, the live suite 29 passed), `flutter build apk --debug` builds, and on the iPhone 17 simulator `app_flow_test`, `session_flow_test`, `transactions_flow_test` and `settings_flow_test` pass, each after a `supabase db reset`. The Android emulator was not used for these fixes, so no Android device test was re-run.
- Android 12+ in dark mode skipped the splash config (the night qualifier outranks the API level): `values-night-v31/styles.xml` now repeats the `Theme.SplashScreen` LaunchTheme. The built APK has a `night-v31` LaunchTheme; `test/platform_config_test.dart` checks every LaunchTheme qualifier has a `-v31` splash.
- iOS launch screen: #0A1F33 with the logo (`LaunchImage` from `assets/launcher/icon_foreground.png`) and light status bar text, instead of the white template, to match Android's splash. Checked with cold-start screenshots on the iPhone 17.
- Portrait lock documented as phones only: iPadOS 26 deprecates `UIRequiresFullScreen`, and Android 16 (targetSdk 36) ignores the orientation lock on sw600dp+ screens. Comments in `Info.plist` and the manifest, and CLAUDE.md, say so.
- Transactions count header: the label only ever got half the row, so "104 spendings · Last 3 months" was cut off next to "-Rs. 189,442" on every iPhone. The total now keeps its natural width (at most 55%) and the label takes the rest; a widget test with the real font checks it at 393 and 375 px, and the iPhone 17 shows it in full.
- Profile: "Edit Profile" was the default system blue on the gradient (about 2.7:1) and the tile icons were system blue; they are now white and `darkBlue`.
- Onboarding "Skip" uses `linkPurple` (5.2:1 instead of 2.9:1 on white), and `accessibility_test` now asserts contrast on onboarding.
- The OFL is a pubspec asset and `registerFontLicenses()` adds it to `LicenseRegistry`, so it ships in the app; the test checks both.
- `tool/check.sh`: a GNU-compatible `mktemp` template, and the health wait needs a 200 (not just any answer).
- `app_flow_test`: a failed cleanup prints the email, uid and error, and the cleanup client is always disposed.
- `test/app_gate_test.dart` no longer filters overflow reports (none occur now).

## Phase 8 (deferred) — Cloud recreation and release hardening
**Goal:** recreate the cloud project from the same migrations. Nothing in this phase is done now.

**Tasks**
1. Create the project, run `supabase link --project-ref <ref>`, then `supabase db push`. Never push `seed.sql`.
2. Run `supabase config push`, or set the same values in the dashboard: site and redirect URLs, the email templates with `{{ .Token }}`, minimum password length 8, confirmations on, and realistic rate limits.
3. Set up custom SMTP (the built-in mailer is heavily rate-limited).
4. Create `env/cloud.json` and run the app with it.
5. Run the integration suite once with a throwaway account.
6. Release hardening:
   - a release keystore with a gitignored `key.properties`
   - Google and Apple sign-in (iOS requires Apple sign-in if Google is offered)
   - privacy policy and terms URLs
   - an optional CI workflow that runs `tool/check.sh`

**Done when** the cloud project passes the same smoke test and integration suite.

## Out of scope / deferred
- Dark mode, notifications, user-defined categories, currency conversion, changing the email address.
- Social login in v1, and deep-link password reset.
- Doing the statistics maths on the server; the app can handle one user's data.
- Recovering the old cloud data, which is gone.

## Risks
- **State redesign.** It touches every dashboard and profile screen. The bloc change and the screen updates land in back-to-back commits, covered by tests, so the app is never half-migrated.
- **Local networking.** The Android emulator needs `10.0.2.2` (or `adb reverse`) and debug-only plain HTTP. A physical device needs the Mac's LAN IP. Getting this wrong looks like an auth failure.
- **Sign-up trigger.** If the trigger breaks, every sign-up fails. pgTAP covers it, and the client-side insert is removed in the same Phase 0 change.
- **Seed fragility.** The seed writes into Supabase's internal auth tables, which can change with CLI upgrades. It stays minimal and local only.
- **Silent RLS failures.** Mistakes show up as empty lists or 0-row writes, not errors. That is why `.select()` follows every write and the two-user tests run before any UI work.
- **Account deletion.** Nothing links `storage.objects` to `auth.users`, so storage files aren't deleted with the account. The app removes the avatar folder through the Storage API first, and `delete_my_account` refuses to run while any file is left under `avatars/<uid>/`, so a skipped or failed cleanup blocks the deletion instead of leaving a public avatar behind. Moving deletion into a service-role Edge Function that does both steps is the option if this ordering ever becomes a problem. `delete_my_account` relies only on the signed-in user's id.
- **Plugin requirements.** `fl_chart` and `image_picker` may raise the Android minSdk or the iOS deployment target, and Flutter 3.47 may bring deprecation warnings.
- **Effort.** Roughly 9 to 11 days in total. Phases 0 to 3 give you a stable, correct app on their own, and Phases 4 to 6 can each ship separately.
