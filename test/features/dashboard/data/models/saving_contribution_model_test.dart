import 'package:flutter_test/flutter_test.dart';
import 'package:wisefox/features/dashboard/data/models/saving_contribution_model.dart';

void main() {
  test('fromSupabase reads a withdrawal with a string amount', () {
    final m = SavingContributionModel.fromSupabase(
      contributionData: {
        'id': 'c-1',
        'saving_id': 'g-1',
        'user_id': 'u-1',
        'amount': '-250.50',
        'note': null,
        'date': '2026-10-10T10:00:00+00:00',
      },
    );
    expect(m.id, 'c-1');
    expect(m.savingId, 'g-1');
    expect(m.amount, -250.5);
    expect(m.isWithdrawal, isTrue);
    expect(m.note, isNull);
    expect(m.date, DateTime.utc(2026, 10, 10, 10).toLocal());
  });

  test('toRpcParams matches add_saving_contribution arguments', () {
    final params =
        SavingContributionModel(
          savingId: 'g-1',
          amount: 100,
          date: DateTime.utc(2026, 10, 17, 8),
          note: 'Bonus',
        ).toRpcParams();
    expect(params, {
      'p_saving_id': 'g-1',
      'p_amount': 100,
      'p_date': '2026-10-17T08:00:00.000Z',
      'p_note': 'Bonus',
    });
  });
}
