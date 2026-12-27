import 'dart:math';

/// Generates room codes and 6-digit Catch Codes.
class CodeGenerator {
  CodeGenerator._();

  static final _rng = Random.secure();

  /// Alphanumeric room code (excludes easily-confused chars: I, O, 0, 1).
  static const String _roomChars =
      'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  /// Generates a random room code of [length] characters (default 6).
  static String generateRoomCode([int length = 6]) {
    return List.generate(
      length,
      (_) => _roomChars[_rng.nextInt(_roomChars.length)],
    ).join();
  }

  /// Generates a numeric Catch Code of [length] digits (default 6).
  static String generateCatchCode([int length = 6]) {
    return List.generate(length, (_) => _rng.nextInt(10).toString()).join();
  }
}
