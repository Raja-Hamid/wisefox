@Tags(['integration'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/features/profile/data/datasources/profile_remote_data_source.dart';

import '../helpers/live_supabase.dart';

void main() {
  late SupabaseClient client;
  SupabaseClient? signedIn;

  setUp(() async {
    client = signedIn = await signIn('demo@wisefox.test', 'password123');
  });

  tearDown(() async {
    await signedIn?.auth.signOut();
    await signedIn?.dispose();
    signedIn = null;
  });

  test('demo user signs in and fetches their profile', () async {
    final profile =
        await ProfileRemoteDataSourceImpl(
          supabaseClient: client,
        ).fetchProfileData();

    expect(profile.id, client.auth.currentUser!.id);
    expect(profile.firstName, isNotEmpty);
  });

  test('demo user sees only their own seeded rows', () async {
    final userId = client.auth.currentUser!.id;

    for (final table in ['incomes', 'spendings', 'savings']) {
      final rows = await client.from(table).select('id, user_id');
      expect(rows, isNotEmpty, reason: '$table should have seed data');
      expect(
        rows.every((row) => row['user_id'] == userId),
        isTrue,
        reason: '$table returned another user\'s rows',
      );
    }
  });
}
