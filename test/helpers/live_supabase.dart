import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wisefox/core/config/env.dart';

/// Builds a plain [SupabaseClient] for live tests against the local stack.
///
/// `Supabase.initialize` can't be used in the test runner because of its
/// plugin dependencies, so each test user gets its own client with token
/// auto-refresh off and in-memory storage. Pass the client straight into the
/// datasources, e.g. `ProfileRemoteDataSourceImpl(supabaseClient: client)`.
///
/// Call [SupabaseClient.dispose] in `tearDown` so the test process can exit.
SupabaseClient buildLiveClient() {
  Env.validate();
  return SupabaseClient(
    Env.supabaseUrl,
    Env.supabaseAnonKey,
    authOptions: AuthClientOptions(
      autoRefreshToken: false,
      pkceAsyncStorage: InMemoryAsyncStorage(),
    ),
  );
}

/// Returns a new client signed in as [email].
Future<SupabaseClient> signIn(String email, String password) async {
  final client = buildLiveClient();
  await client.auth.signInWithPassword(email: email, password: password);
  return client;
}

class InMemoryAsyncStorage extends GotrueAsyncStorage {
  final _items = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _items[key];

  @override
  Future<void> setItem({required String key, required String value}) async {
    _items[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    _items.remove(key);
  }
}
