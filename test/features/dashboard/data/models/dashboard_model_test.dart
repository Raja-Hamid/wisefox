import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/dashboard/data/models/dashboard_model.dart';
import 'package:wisefox/features/dashboard/data/models/user_model.dart';

void main() {
  final model = DashboardModel.fromSupabase(
    userData: {
      'id': 'u-1',
      'email': 'demo@wisefox.test',
      'first_name': 'Demo',
      'last_name': 'Fox',
      'avatar_path': null,
      'currency': 'PKR',
    },
    incomeData: [
      {'id': 'i-1', 'type': 'Salary', 'amount': 1000, 'date': '2026-10-01'},
      {
        'id': 'i-2',
        'type': 'Freelance',
        'amount': '500.25',
        'description': null,
        'date': '2026-10-02T00:00:00Z',
      },
    ],
    spendingData: [
      {'id': 's-1', 'category': 'Food', 'amount': 200.25, 'date': '2026-10-03'},
    ],
    savingData: [
      {
        'id': 'g-1',
        'category': 'Vehicle',
        'description': 'Car',
        'total_amount': 1000,
        'saved_amount': 300,
        'deadline': '2027-01-01',
      },
      {
        'id': 'g-2',
        'category': 'Property',
        'description': 'House',
        'total_amount': '5000',
        'saved_amount': '200.5',
        'deadline': '2028-01-01',
      },
    ],
  );

  test('computes totals', () {
    expect(model.totalIncome, 1500.25);
    expect(model.totalSpending, 200.25);
    expect(model.totalBalance, 1300.0);
    expect(model.totalSaved, 500.5);
  });

  test('reads the profile including avatar and currency', () {
    final user = model.user as UserModel;
    expect(user.currency, 'PKR');
    expect(user.avatarPath, isNull);
    expect(model.userName, 'Demo Fox');
  });

  test('userName is never "null null"', () {
    final empty = DashboardModel.fromSupabase(
      userData: {'id': 'u-1', 'first_name': null, 'last_name': null},
      incomeData: const [],
      spendingData: const [],
      savingData: const [],
    );
    expect(empty.userName, '');
    expect(empty.totalSaved, 0);
  });
}
