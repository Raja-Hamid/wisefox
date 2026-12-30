@Tags(['integration'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/errors/exceptions.dart';
import 'package:wisefox/core/errors/guard.dart';
import 'package:wisefox/features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import 'package:wisefox/features/dashboard/data/models/income_model.dart';
import 'package:wisefox/features/dashboard/data/models/saving_model.dart';
import 'package:wisefox/features/dashboard/data/models/spending_model.dart';
import 'package:wisefox/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/features/dashboard/domain/entities/income_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/saving_entity.dart';
import 'package:wisefox/features/dashboard/domain/entities/spending_entity.dart';

import '../helpers/live_supabase.dart';

const _password = 'password123';
const _marker = 'it-dashboard';

Matcher _serverError(Object message) => throwsA(
  isA<ServerException>().having((e) => e.message, 'message', message),
);

void main() {
  late SupabaseClient clientA;
  late SupabaseClient clientB;
  late DashboardRemoteDataSourceImpl dsA;
  late DashboardRemoteDataSourceImpl dsB;

  /// Rows created by this file, removed in tearDownAll even if a test fails.
  final created = <SupabaseClient, Map<String, Set<String>>>{};

  void track(SupabaseClient client, String table, String? id) {
    if (id == null) return;
    created.putIfAbsent(client, () => {}).putIfAbsent(table, () => {}).add(id);
  }

  setUpAll(() async {
    clientA = await signIn('demo@wisefox.test', _password);
    clientB = await signIn('second@wisefox.test', _password);
    dsA = DashboardRemoteDataSourceImpl(supabaseClient: clientA);
    dsB = DashboardRemoteDataSourceImpl(supabaseClient: clientB);
  });

  tearDownAll(() async {
    for (final entry in created.entries) {
      for (final table in entry.value.entries) {
        if (table.value.isEmpty) continue;
        await entry.key
            .from(table.key)
            .delete()
            .inFilter('id', table.value.toList());
      }
    }
    for (final client in [clientA, clientB]) {
      await client.auth.signOut();
      await client.dispose();
    }
  });

  IncomeModel newIncome() => IncomeModel(
    type: IncomeType.pocketMoney,
    amount: 1234.56,
    description: '$_marker income',
    date: DateTime(2026, 10, 17, 9, 30),
  );

  SpendingModel newSpending() => SpendingModel(
    category: SpendingCategory.entertainment,
    amount: 99.99,
    description: '$_marker spending',
    date: DateTime(2026, 10, 16, 21, 5),
  );

  SavingModel newSaving({double total = 1000, double saved = 100}) =>
      SavingModel(
        category: SavingsCategory.electronicGadget,
        description: '$_marker goal',
        totalAmount: total,
        savedAmount: saved,
        deadline: DateTime(2027, 3, 31),
      );

  test('getDashboardData parses every seeded row for the demo user', () async {
    final data = await dsA.getDashboardData();

    final incomes = await clientA.from('incomes').select('id');
    final spendings = await clientA.from('spendings').select('id');
    final savings = await clientA.from('savings').select('id');

    expect(data.user.id, clientA.auth.currentUser!.id);
    expect(data.userName, isNotEmpty);
    expect(data.userName, isNot(contains('null')));
    expect(data.user.currency, isNotNull);
    expect(data.incomes, hasLength(incomes.length));
    expect(data.spendings, hasLength(spendings.length));
    expect(data.savings, hasLength(savings.length));
    expect(data.incomes, isNotEmpty);
    expect(data.totalIncome, greaterThan(0));
    expect(data.totalSaved, greaterThan(0));

    // Ordering: incomes/spendings newest first, savings by nearest deadline.
    for (var i = 1; i < data.incomes.length; i++) {
      expect(data.incomes[i - 1].date.isBefore(data.incomes[i].date), isFalse);
    }
    for (var i = 1; i < data.spendings.length; i++) {
      expect(
        data.spendings[i - 1].date.isBefore(data.spendings[i].date),
        isFalse,
      );
    }
    for (var i = 1; i < data.savings.length; i++) {
      expect(
        data.savings[i - 1].deadline.isAfter(data.savings[i].deadline),
        isFalse,
      );
    }

    // Seeded categories are all known values, so none should fall back.
    final rawSavings = await clientA.from('savings').select('category');
    final nonOther = rawSavings.where((r) => r['category'] != 'Other').length;
    expect(
      data.savings.where((s) => s.category != SavingsCategory.other).length,
      nonOther,
    );
  });

  test('the repository returns the seeded dashboard as Right', () async {
    final result =
        await DashboardRepositoryImpl(remoteDataSource: dsA).getDashboardData();
    expect(result.isRight(), isTrue);
  });

  for (final who in ['A', 'B']) {
    group('user $who CRUD', () {
      late SupabaseClient client;
      late DashboardRemoteDataSourceImpl ds;

      setUp(() {
        client = who == 'A' ? clientA : clientB;
        ds = who == 'A' ? dsA : dsB;
      });

      test('incomes', () async {
        final input = newIncome();
        final added = await ds.addIncome(income: input);
        track(client, 'incomes', added.id);

        expect(added.id, isNotNull);
        expect(added.type, input.type);
        expect(added.amount, input.amount);
        expect(added.description, input.description);
        expect(added.date, input.date);

        expect((await ds.getIncomes()).map((e) => e.id), contains(added.id));

        final updated = await ds.updateIncome(
          income: IncomeModel.fromEntity(
            entity: added.copyWith(
              type: IncomeType.freelance,
              amount: 10.5,
              date: DateTime(2026, 1, 2, 3, 4),
            ),
          ),
        );
        expect(updated.id, added.id);
        expect(updated.type, IncomeType.freelance);
        expect(updated.amount, 10.5);
        expect(updated.date, DateTime(2026, 1, 2, 3, 4));

        expect(await ds.deleteIncome(id: added.id!), added.id);
        expect(
          (await ds.getIncomes()).map((e) => e.id),
          isNot(contains(added.id)),
        );
        await expectLater(
          () => ds.deleteIncome(id: added.id!),
          _serverError('Not found'),
        );
      });

      test('spendings', () async {
        final input = newSpending();
        final added = await ds.addSpending(spending: input);
        track(client, 'spendings', added.id);

        expect(added.id, isNotNull);
        expect(added.toEntity(), input.toEntity().copyWith(id: added.id));
        expect((await ds.getSpendings()).map((e) => e.id), contains(added.id));

        final updated = await ds.updateSpending(
          spending: SpendingModel.fromEntity(
            entity: added.copyWith(
              category: SpendingCategory.shopping,
              description: () => 'changed',
            ),
          ),
        );
        expect(updated.category, SpendingCategory.shopping);
        expect(updated.description, 'changed');
        expect(updated.amount, input.amount);

        expect(await ds.deleteSpending(id: added.id!), added.id);
        expect(
          (await ds.getSpendings()).map((e) => e.id),
          isNot(contains(added.id)),
        );
      });

      test('savings', () async {
        final input = newSaving();
        final added = await ds.addSaving(saving: input);
        track(client, 'savings', added.id);

        expect(added.id, isNotNull);
        expect(added.toEntity(), input.toEntity().copyWith(id: added.id));
        expect((await ds.getSavings()).map((e) => e.id), contains(added.id));

        // saved_amount is not part of the update, so this must not hit the
        // saved_amount guard (42501) even though the entity carries it.
        final updated = await ds.updateSaving(
          saving: SavingModel.fromEntity(
            entity: added.copyWith(
              category: SavingsCategory.education,
              totalAmount: 5000,
              savedAmount: 999,
              deadline: DateTime(2028, 12, 1),
            ),
          ),
        );
        expect(updated.category, SavingsCategory.education);
        expect(updated.totalAmount, 5000);
        expect(updated.savedAmount, 100);
        expect(updated.deadline, DateTime(2028, 12, 1));

        expect(await ds.deleteSaving(id: added.id!), added.id);
        expect(
          (await ds.getSavings()).map((e) => e.id),
          isNot(contains(added.id)),
        );
      });
    });
  }

  group('isolation', () {
    test("user B cannot update or delete user A's rows", () async {
      final income = await dsA.addIncome(income: newIncome());
      track(clientA, 'incomes', income.id);
      final spending = await dsA.addSpending(spending: newSpending());
      track(clientA, 'spendings', spending.id);
      final saving = await dsA.addSaving(saving: newSaving());
      track(clientA, 'savings', saving.id);

      await expectLater(
        () => dsB.updateIncome(income: income),
        _serverError(ErrorMessages.notFound),
      );
      await expectLater(
        () => dsB.deleteIncome(id: income.id!),
        _serverError(ErrorMessages.notFound),
      );
      await expectLater(
        () => dsB.updateSpending(spending: spending),
        _serverError(ErrorMessages.notFound),
      );
      await expectLater(
        () => dsB.deleteSpending(id: spending.id!),
        _serverError(ErrorMessages.notFound),
      );
      await expectLater(
        () => dsB.updateSaving(saving: saving),
        _serverError(ErrorMessages.notFound),
      );
      await expectLater(
        () => dsB.deleteSaving(id: saving.id!),
        _serverError(ErrorMessages.notFound),
      );
      await expectLater(
        () => dsB.addContribution(
          savingId: saving.id!,
          amount: 1,
          date: DateTime.now(),
        ),
        _serverError('Saving goal not found'),
      );
      expect(await dsB.getContributions(savingId: saving.id!), isEmpty);

      // A's rows are untouched.
      expect((await dsA.getIncomes()).map((e) => e.id), contains(income.id));
      expect(
        (await dsA.getSpendings()).map((e) => e.id),
        contains(spending.id),
      );
      final savings = await dsA.getSavings();
      expect(savings.firstWhere((s) => s.id == saving.id), saving);
    });
  });

  group('savings rules', () {
    test('saved > total comes back as a friendly failure', () async {
      await expectLater(
        () => dsA.addSaving(saving: newSaving(total: 100, saved: 500)),
        _serverError(ErrorMessages.invalidValues),
      );

      final result = await DashboardRepositoryImpl(
        remoteDataSource: dsA,
      ).addSaving(entity: newSaving(total: 100, saved: 500));
      expect(
        result.getLeft().toNullable(),
        const Failure(ErrorMessages.invalidValues),
      );

      // Lowering the total below the saved amount is rejected the same way.
      final saving = await dsA.addSaving(saving: newSaving(saved: 500));
      track(clientA, 'savings', saving.id);
      await expectLater(
        () => dsA.updateSaving(
          saving: SavingModel.fromEntity(
            entity: saving.copyWith(totalAmount: 100),
          ),
        ),
        _serverError(ErrorMessages.invalidValues),
      );
    });

    test('contributions deposit, withdraw and reject overdraws', () async {
      final saving = await dsA.addSaving(saving: newSaving());
      track(clientA, 'savings', saving.id);
      final id = saving.id!;

      var updated = await dsA.addContribution(
        savingId: id,
        amount: 250.25,
        date: DateTime(2026, 10, 1, 12),
        note: 'Bonus',
      );
      expect(updated.id, id);
      expect(updated.savedAmount, 350.25);

      updated = await dsA.addContribution(
        savingId: id,
        amount: -50.25,
        date: DateTime(2026, 10, 5, 12),
      );
      expect(updated.savedAmount, 300);

      // The goal's starting saved amount (100) is recorded by the
      // record_opening_deposit trigger, dated when the goal was created.
      final all = await dsA.getContributions(savingId: id);
      final opening = all.where((c) => c.note == 'Opening deposit').toList();
      expect(opening.map((c) => c.amount), [100]);
      expect(
        all.fold<double>(0, (sum, c) => sum + c.amount),
        updated.savedAmount,
      );
      final contributions =
          all.where((c) => c.note != 'Opening deposit').toList();
      expect(contributions.map((c) => c.amount), [-50.25, 250.25]);
      expect(contributions.last.note, 'Bonus');
      expect(contributions.last.date, DateTime(2026, 10, 1, 12));
      expect(contributions.first.isWithdrawal, isTrue);

      await expectLater(
        () => dsA.addContribution(
          savingId: id,
          amount: -1000,
          date: DateTime.now(),
        ),
        throwsA(
          isA<ServerException>().having(
            (e) => e.message,
            'message',
            contains('exceeds the saved amount'),
          ),
        ),
      );
      await expectLater(
        () => dsA.addContribution(
          savingId: id,
          amount: 5000,
          date: DateTime.now(),
        ),
        throwsA(
          isA<ServerException>().having(
            (e) => e.message,
            'message',
            contains('exceed the target'),
          ),
        ),
      );
      await expectLater(
        () =>
            dsA.addContribution(savingId: id, amount: 0, date: DateTime.now()),
        _serverError('Contribution amount must not be zero'),
      );

      // Rejected attempts leave the balance as it was.
      final after = (await dsA.getSavings()).firstWhere((s) => s.id == id);
      expect(after.savedAmount, 300);
    });
  });

  test('a signed-out client gets "You are signed out"', () async {
    final client = buildLiveClient();
    addTearDown(client.dispose);
    final ds = DashboardRemoteDataSourceImpl(supabaseClient: client);
    await expectLater(
      () => ds.getDashboardData(),
      _serverError('You are signed out'),
    );
    await expectLater(
      () => ds.addIncome(income: newIncome()),
      _serverError('You are signed out'),
    );
  });
}
