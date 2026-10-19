import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/config/env.dart';
import 'package:wisefox/features/authorization/data/datasources/auth_remote_data_source.dart';
import 'package:wisefox/features/authorization/data/repositories/auth_repository_impl.dart';
import 'package:wisefox/features/authorization/domain/repositories/auth_repository.dart';
import 'package:wisefox/features/authorization/domain/usecases/reauthenticate_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/request_password_reset_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/set_new_password_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/sign_in_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/sign_up_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/verify_recovery_otp_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/watch_auth_status_use_case.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/features/authorization/presentation/bloc/session_bloc.dart';
import 'package:wisefox/features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import 'package:wisefox/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:wisefox/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:wisefox/features/dashboard/domain/usecases/add_contribution_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/add_income_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/add_saving_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/add_spending_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/delete_income_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/delete_saving_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/delete_spending_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/fetch_contributions_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/fetch_dashboard_data.dart';
import 'package:wisefox/features/dashboard/domain/usecases/fetch_incomes_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/fetch_savings_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/fetch_spendings_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/update_income_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/update_saving_use_case.dart';
import 'package:wisefox/features/dashboard/domain/usecases/update_spending_use_case.dart';
import 'package:wisefox/features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'package:wisefox/features/dashboard/presentation/cubit/contributions_cubit.dart';
import 'package:wisefox/features/onboarding/data/onboarding_store.dart';
import 'package:wisefox/features/profile/data/datasources/avatar_image_source.dart';
import 'package:wisefox/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:wisefox/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:wisefox/features/profile/domain/repositories/profile_repository.dart';
import 'package:wisefox/features/profile/domain/usecases/delete_account_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/fetch_profile_data_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/remove_avatar_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/sign_out_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/update_currency_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/update_password_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/update_profile_use_case.dart';
import 'package:wisefox/features/profile/domain/usecases/upload_avatar_use_case.dart';
import 'package:wisefox/features/profile/presentation/bloc/profile_bloc.dart';

final di = GetIt.instance;

/// Initializes Supabase and registers every dependency.
///
/// Pass [client] to skip `Env.validate()` and `Supabase.initialize` and use
/// that client instead (tests construct a plain [SupabaseClient]).
Future<void> init({SupabaseClient? client}) async {
  if (client == null) {
    Env.validate();
    await Supabase.initialize(
      url: Env.supabaseUrl,
      anonKey: Env.supabaseAnonKey,
    );
  }
  final supabaseClient = client ?? Supabase.instance.client;
  di.registerLazySingleton<SupabaseClient>(() => supabaseClient);

  // ONBOARDING
  di.registerLazySingleton<OnboardingStore>(() => SharedPrefsOnboardingStore());

  // AUTH INJECTIONS
  di.registerLazySingleton<AuthRemoteDataSource>(
    () => AuthRemoteDataSourceImpl(supabaseClient: di()),
  );
  di.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(remoteDataSource: di()),
  );
  di.registerLazySingleton(() => SignUpUseCase(repository: di()));
  di.registerLazySingleton(() => SignInUseCase(repository: di()));
  di.registerLazySingleton(() => RequestPasswordResetUseCase(repository: di()));
  di.registerLazySingleton(() => VerifyRecoveryOtpUseCase(repository: di()));
  di.registerLazySingleton(() => SetNewPasswordUseCase(repository: di()));
  di.registerLazySingleton(() => ReauthenticateUseCase(repository: di()));
  di.registerLazySingleton(() => WatchAuthStatusUseCase(repository: di()));
  di.registerFactory(
    () => AuthBloc(
      signUpUseCase: di(),
      signInUseCase: di(),
      requestPasswordResetUseCase: di(),
      verifyRecoveryOtpUseCase: di(),
      setNewPasswordUseCase: di(),
    ),
  );
  // Provided once at the root (main.dart), so a factory is enough.
  di.registerFactory(
    () => SessionBloc(watchAuthStatusUseCase: di(), signOutUseCase: di()),
  );

  // DASHBOARD INJECTIONS
  di.registerLazySingleton<DashboardRemoteDataSource>(
    () => DashboardRemoteDataSourceImpl(supabaseClient: di()),
  );
  di.registerLazySingleton<DashboardRepository>(
    () => DashboardRepositoryImpl(remoteDataSource: di()),
  );
  di.registerLazySingleton(() => FetchDashboardDataUseCase(repository: di()));
  di.registerLazySingleton(() => FetchIncomeUseCase(repository: di()));
  di.registerLazySingleton(() => FetchSavingsUseCase(repository: di()));
  di.registerLazySingleton(() => FetchSpendingsUseCase(repository: di()));
  di.registerLazySingleton(() => AddIncomeUseCase(repository: di()));
  di.registerLazySingleton(() => AddSavingUseCase(repository: di()));
  di.registerLazySingleton(() => AddSpendingUseCase(repository: di()));
  di.registerLazySingleton(() => UpdateIncomeUseCase(repository: di()));
  di.registerLazySingleton(() => UpdateSavingUseCase(repository: di()));
  di.registerLazySingleton(() => UpdateSpendingUseCase(repository: di()));
  di.registerLazySingleton(() => DeleteIncomeUseCase(repository: di()));
  di.registerLazySingleton(() => DeleteSavingUseCase(repository: di()));
  di.registerLazySingleton(() => DeleteSpendingUseCase(repository: di()));
  di.registerLazySingleton(() => FetchContributionsUseCase(repository: di()));
  di.registerLazySingleton(() => AddContributionUseCase(repository: di()));
  di.registerFactory(
    () => DashboardBloc(
      fetchDashboardDataUseCase: di(),
      addIncomeUseCase: di(),
      updateIncomeUseCase: di(),
      deleteIncomeUseCase: di(),
      addSpendingUseCase: di(),
      updateSpendingUseCase: di(),
      deleteSpendingUseCase: di(),
      addSavingUseCase: di(),
      updateSavingUseCase: di(),
      deleteSavingUseCase: di(),
      addContributionUseCase: di(),
    ),
  );
  // One per goal detail screen (SavingDetailScreen.route).
  di.registerFactory(() => ContributionsCubit(fetchContributionsUseCase: di()));

  // PROFILE INJECTIONS
  di.registerLazySingleton<ProfileRemoteDataSource>(
    () => ProfileRemoteDataSourceImpl(supabaseClient: di()),
  );
  di.registerLazySingleton<ProfileRepository>(
    () => ProfileRepositoryImpl(remoteDataSource: di()),
  );
  // The camera / photo library seam; tests register a fake instead.
  di.registerLazySingleton<AvatarImageSource>(() => ImagePickerAvatarSource());
  di.registerLazySingleton(() => SignOutUseCase(repository: di()));
  di.registerLazySingleton(() => FetchProfileDataUseCase(repository: di()));
  di.registerLazySingleton(() => UpdateProfileUseCase(repository: di()));
  di.registerLazySingleton(() => UpdatePasswordUseCase(repository: di()));
  di.registerLazySingleton(() => UpdateCurrencyUseCase(repository: di()));
  di.registerLazySingleton(() => UploadAvatarUseCase(repository: di()));
  di.registerLazySingleton(() => RemoveAvatarUseCase(repository: di()));
  di.registerLazySingleton(() => DeleteAccountUseCase(repository: di()));
  di.registerFactory(
    () => ProfileBloc(
      fetchProfileDataUseCase: di(),
      updateProfileUseCase: di(),
      updatePasswordUseCase: di(),
      reauthenticateUseCase: di(),
      uploadAvatarUseCase: di(),
      removeAvatarUseCase: di(),
      updateCurrencyUseCase: di(),
      deleteAccountUseCase: di(),
      signOutUseCase: di(),
    ),
  );
}
