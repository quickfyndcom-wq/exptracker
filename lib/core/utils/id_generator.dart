import 'package:uuid/uuid.dart';

class IdGenerator {
  IdGenerator._();
  static const _uuid = Uuid();

  static String newId() => _uuid.v4();

  /// Deterministic operation id to prevent duplicates.
  static String operationId(String prefix, String seed) =>
      '$prefix:${seed.hashCode.toRadixString(16)}';
}
