import 'package:equatable/equatable.dart';

sealed class Failure extends Equatable {
  const Failure(this.message);
  final String message;

  @override
  List<Object?> get props => [message];
}

class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

class NotFoundFailure extends Failure {
  const NotFoundFailure(super.message);
}

class DatabaseFailure extends Failure {
  const DatabaseFailure(super.message);
}

class AuthFailure extends Failure {
  const AuthFailure(super.message);
}

class InsufficientBalanceFailure extends Failure {
  const InsufficientBalanceFailure(super.message);
}

class DuplicateOperationFailure extends Failure {
  const DuplicateOperationFailure(super.message);
}

class BackupFailure extends Failure {
  const BackupFailure(super.message);
}

class ConflictFailure extends Failure {
  const ConflictFailure(super.message);
}
