/// Thrown by datasources when a remote call fails. [message] is meant to be
/// shown to the user; see `guardRemote` in `guard.dart`.
class ServerException implements Exception {
  final String message;

  const ServerException({required this.message});

  @override
  String toString() => message;
}
