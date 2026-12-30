import 'package:fpdart/fpdart.dart';
import 'package:wisefox/core/errors/failures.dart';
import 'package:wisefox/features/authorization/domain/entities/auth_status.dart';
import 'package:wisefox/features/authorization/domain/repositories/auth_repository.dart';

/// Streams session changes, starting with the restored session. Not a
/// [UseCase] because it returns a stream rather than a single result.
class WatchAuthStatusUseCase {
  final AuthRepository repository;

  WatchAuthStatusUseCase({required this.repository});

  Stream<Either<Failure, AuthStatus>> call() => repository.watchAuthStatus();
}
