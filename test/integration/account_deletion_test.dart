@Tags(['integration'])
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/usecases/use_case.dart';
import 'package:wisefox/features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import 'package:wisefox/features/dashboard/data/models/income_model.dart';
import 'package:wisefox/features/dashboard/data/models/saving_model.dart';
import 'package:wisefox/features/dashboard/data/models/spending_model.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';
import 'package:wisefox/features/profile/data/datasources/profile_remote_data_source.dart';
import 'package:wisefox/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:wisefox/features/profile/domain/usecases/delete_account_use_case.dart';

import '../helpers/live_supabase.dart';

const _password = 'password123';

/// A valid 1x1 transparent PNG.
final _png = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
  ),
);

/// Account deletion through the app's real path (DeleteAccountUseCase →
/// ProfileRepositoryImpl → ProfileRemoteDataSourceImpl.deleteAccount) for a
/// throwaway user that owns one row of every kind plus an avatar file.
///
/// The anon key cannot see other users' rows, so this asserts what a client
/// can observe: the session ends, the avatar is no longer served and the
/// credentials stop working. The rows themselves (auth.users, profiles,
/// incomes, spendings, savings, saving_contributions, storage.objects) are
/// counted with psql against the local database; the uid is printed for that.
void main() {
  final clients = <SupabaseClient>[];

  tearDown(() async {
    for (final c in clients) {
      await c.dispose();
    }
    clients.clear();
  });

  test(
    'deleting the account removes the user, its data and its avatar',
    () async {
      final email =
          'delete+${DateTime.now().microsecondsSinceEpoch}@wisefox.test';
      final client = buildLiveClient();
      clients.add(client);
      final signUp = await client.auth.signUp(
        email: email,
        password: _password,
        data: {'first_name': 'Delete', 'last_name': 'Me'},
      );
      final uid = signUp.user!.id;
      expect(client.auth.currentSession, isNotNull);
      // ignore: avoid_print
      print('account_deletion_test uid=$uid email=$email');

      final profileDs = ProfileRemoteDataSourceImpl(supabaseClient: client);
      final dashboardDs = DashboardRemoteDataSourceImpl(supabaseClient: client);

      // If an expectation fails before the deletion, remove the throwaway user
      // anyway so nothing leaks into later runs.
      addTearDown(() async {
        if (client.auth.currentSession == null) return;
        try {
          await profileDs.removeAvatar();
        } catch (_) {}
        try {
          await client.rpc('delete_my_account');
        } catch (_) {}
      });

      // One row of every kind.
      final income = await dashboardDs.addIncome(
        income: IncomeModel(
          type: IncomeType.salary,
          amount: 5000,
          description: 'it-delete income',
          date: DateTime.now().subtract(const Duration(days: 1)),
        ),
      );
      final spending = await dashboardDs.addSpending(
        spending: SpendingModel(
          category: SpendingCategory.food,
          amount: 120,
          description: 'it-delete spending',
          date: DateTime.now().subtract(const Duration(hours: 2)),
        ),
      );
      final saving = await dashboardDs.addSaving(
        saving: SavingModel(
          category: SavingsCategory.education,
          description: 'it-delete goal',
          totalAmount: 10000,
          savedAmount: 0,
          deadline: DateTime.now().add(const Duration(days: 180)),
        ),
      );
      final funded = await dashboardDs.addContribution(
        savingId: saving.id!,
        amount: 750,
        date: DateTime.now(),
        note: 'it-delete contribution',
      );
      expect(funded.savedAmount, 750);
      final profile = await profileDs.uploadAvatar(
        bytes: _png,
        contentType: 'image/png',
      );
      final avatarUrl = profileDs.avatarPublicUrl(profile.avatarPath!);
      expect(profile.avatarPath, startsWith('$uid/'));
      expect((await http.get(Uri.parse(avatarUrl))).statusCode, 200);

      // Everything is visible to the owner before the deletion.
      Future<int> count(String table, {String column = 'user_id'}) async =>
          (await client.from(table).select('id').eq(column, uid)).length;
      expect(await count('profiles', column: 'id'), 1);
      expect(await count('incomes'), 1);
      expect(await count('spendings'), 1);
      expect(await count('savings'), 1);
      expect(await count('saving_contributions'), 1);
      expect(
        await client.storage
            .from(ProfileRemoteDataSourceImpl.avatarsBucket)
            .list(path: uid),
        hasLength(1),
      );
      expect(income.id, isNotNull);
      expect(spending.id, isNotNull);

      final deleteAccount = DeleteAccountUseCase(
        repository: ProfileRepositoryImpl(remoteDataSource: profileDs),
      );
      final result = await deleteAccount(NoParams());
      expect(result.isRight(), isTrue, reason: '$result');

      expect(client.auth.currentSession, isNull);
      expect((await http.get(Uri.parse(avatarUrl))).statusCode, isNot(200));

      final again = buildLiveClient();
      clients.add(again);
      await expectLater(
        again.auth.signInWithPassword(email: email, password: _password),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            'invalid_credentials',
          ),
        ),
      );
    },
  );
}
