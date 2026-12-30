import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/dependency_injection.dart';
import 'package:wisefox/features/authorization/domain/repositories/auth_repository.dart';
import 'package:wisefox/features/authorization/domain/usecases/reauthenticate_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/request_password_reset_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/set_new_password_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/sign_in_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/sign_up_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/verify_recovery_otp_use_case.dart';
import 'package:wisefox/features/authorization/domain/usecases/watch_auth_status_use_case.dart';
import 'package:wisefox/features/authorization/data/datasources/auth_remote_data_source.dart';
import 'package:wisefox/features/authorization/presentation/bloc/auth_bloc.dart';
import 'package:wisefox/features/authorization/presentation/bloc/session_bloc.dart';
import 'package:wisefox/features/dashboard/data/datasources/dashboard_remote_data_source.dart';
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

import 'helpers/live_supabase.dart';

void main() {
  late SupabaseClient client;

  setUp(() async {
    await di.reset();
    // A plain client; nothing here sends a request.
    client = SupabaseClient(
      'http://localhost',
      'test-anon-key',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: InMemoryAsyncStorage(),
      ),
    );
    await init(client: client);
  });

  tearDown(() async {
    await di.reset();
    await client.dispose();
  });

  test('uses the injected client', () {
    expect(identical(di<SupabaseClient>(), client), isTrue);
  });

  final resolvers = <String, Object Function()>{
    // Auth
    'AuthRemoteDataSource': () => di<AuthRemoteDataSource>(),
    'AuthRepository': () => di<AuthRepository>(),
    'SignUpUseCase': () => di<SignUpUseCase>(),
    'SignInUseCase': () => di<SignInUseCase>(),
    'RequestPasswordResetUseCase': () => di<RequestPasswordResetUseCase>(),
    'VerifyRecoveryOtpUseCase': () => di<VerifyRecoveryOtpUseCase>(),
    'SetNewPasswordUseCase': () => di<SetNewPasswordUseCase>(),
    'ReauthenticateUseCase': () => di<ReauthenticateUseCase>(),
    'WatchAuthStatusUseCase': () => di<WatchAuthStatusUseCase>(),
    'AuthBloc': () => di<AuthBloc>(),
    'SessionBloc': () => di<SessionBloc>(),
    // Onboarding
    'OnboardingStore': () => di<OnboardingStore>(),
    // Dashboard
    'DashboardRemoteDataSource': () => di<DashboardRemoteDataSource>(),
    'DashboardRepository': () => di<DashboardRepository>(),
    'FetchDashboardDataUseCase': () => di<FetchDashboardDataUseCase>(),
    'FetchIncomeUseCase': () => di<FetchIncomeUseCase>(),
    'FetchSavingsUseCase': () => di<FetchSavingsUseCase>(),
    'FetchSpendingsUseCase': () => di<FetchSpendingsUseCase>(),
    'AddIncomeUseCase': () => di<AddIncomeUseCase>(),
    'AddSavingUseCase': () => di<AddSavingUseCase>(),
    'AddSpendingUseCase': () => di<AddSpendingUseCase>(),
    'UpdateIncomeUseCase': () => di<UpdateIncomeUseCase>(),
    'UpdateSavingUseCase': () => di<UpdateSavingUseCase>(),
    'UpdateSpendingUseCase': () => di<UpdateSpendingUseCase>(),
    'DeleteIncomeUseCase': () => di<DeleteIncomeUseCase>(),
    'DeleteSavingUseCase': () => di<DeleteSavingUseCase>(),
    'DeleteSpendingUseCase': () => di<DeleteSpendingUseCase>(),
    'FetchContributionsUseCase': () => di<FetchContributionsUseCase>(),
    'AddContributionUseCase': () => di<AddContributionUseCase>(),
    'DashboardBloc': () => di<DashboardBloc>(),
    'ContributionsCubit': () => di<ContributionsCubit>(),
    // Profile
    'ProfileRemoteDataSource': () => di<ProfileRemoteDataSource>(),
    'ProfileRepository': () => di<ProfileRepository>(),
    'AvatarImageSource': () => di<AvatarImageSource>(),
    'SignOutUseCase': () => di<SignOutUseCase>(),
    'FetchProfileDataUseCase': () => di<FetchProfileDataUseCase>(),
    'UpdateProfileUseCase': () => di<UpdateProfileUseCase>(),
    'UpdatePasswordUseCase': () => di<UpdatePasswordUseCase>(),
    'UpdateCurrencyUseCase': () => di<UpdateCurrencyUseCase>(),
    'UploadAvatarUseCase': () => di<UploadAvatarUseCase>(),
    'RemoveAvatarUseCase': () => di<RemoveAvatarUseCase>(),
    'DeleteAccountUseCase': () => di<DeleteAccountUseCase>(),
    'ProfileBloc': () => di<ProfileBloc>(),
  };

  for (final entry in resolvers.entries) {
    test('resolves ${entry.key}', () {
      expect(entry.value(), isNotNull);
    });
  }

  test('lazy singletons are shared, blocs are factories', () {
    expect(identical(di<SignInUseCase>(), di<SignInUseCase>()), isTrue);
    expect(
      identical(di<DashboardRepository>(), di<DashboardRepository>()),
      isTrue,
    );
    final a = di<AuthBloc>();
    final b = di<AuthBloc>();
    expect(identical(a, b), isFalse);
    a.close();
    b.close();
    final c = di<ContributionsCubit>();
    final d = di<ContributionsCubit>();
    expect(identical(c, d), isFalse);
    c.close();
    d.close();
  });
}
