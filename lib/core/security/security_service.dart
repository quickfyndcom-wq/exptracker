import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../constants/app_constants.dart';
import '../errors/failures.dart';

class SecurityService {
  SecurityService({
    FlutterSecureStorage? storage,
    LocalAuthentication? localAuth,
  }) : _storage =
           storage ??
           const FlutterSecureStorage(
             aOptions: AndroidOptions(encryptedSharedPreferences: true),
           ),
       _localAuth = localAuth ?? LocalAuthentication();

  final FlutterSecureStorage _storage;
  final LocalAuthentication _localAuth;

  static const _pinHashKey = '${AppConstants.secureStoragePrefix}pin_hash';
  static const _pinSaltKey = '${AppConstants.secureStoragePrefix}pin_salt';
  static const _biometricKey =
      '${AppConstants.secureStoragePrefix}biometric_enabled';
  static const _lockedKey = '${AppConstants.secureStoragePrefix}locked';

  Future<bool> hasPin() async {
    final hash = await _storage.read(key: _pinHashKey);
    return hash != null && hash.isNotEmpty;
  }

  Future<void> setPin(String pin) async {
    if (pin.length != AppConstants.pinLength || int.tryParse(pin) == null) {
      throw const ValidationFailure('PIN must be 4 digits');
    }
    final salt = DateTime.now().microsecondsSinceEpoch.toString();
    final hash = _hash(pin, salt);
    await _storage.write(key: _pinSaltKey, value: salt);
    await _storage.write(key: _pinHashKey, value: hash);
  }

  Future<bool> verifyPin(String pin) async {
    final salt = await _storage.read(key: _pinSaltKey);
    final hash = await _storage.read(key: _pinHashKey);
    if (salt == null || hash == null) return false;
    return _hash(pin, salt) == hash;
  }

  Future<void> clearPin() async {
    await _storage.delete(key: _pinHashKey);
    await _storage.delete(key: _pinSaltKey);
  }

  Future<void> setBiometricEnabled(bool enabled) async {
    await _storage.write(key: _biometricKey, value: enabled ? 'true' : 'false');
  }

  Future<bool> isBiometricEnabled() async {
    return (await _storage.read(key: _biometricKey)) == 'true';
  }

  Future<bool> canCheckBiometrics() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      if (!supported) return false;
      final canCheck = await _localAuth.canCheckBiometrics;
      if (canCheck) return true;
      final types = await _localAuth.getAvailableBiometrics();
      return types.isNotEmpty;
    } on PlatformException {
      return false;
    }
  }

  Future<List<BiometricType>> availableBiometrics() async {
    try {
      return await _localAuth.getAvailableBiometrics();
    } on PlatformException {
      return const [];
    }
  }

  /// True when the user turned biometrics on and the device can use them.
  Future<bool> isBiometricUnlockReady() async {
    return await isBiometricEnabled() && await canCheckBiometrics();
  }

  /// `face`, `fingerprint`, or `generic`.
  Future<String> biometricKind() async {
    final types = await availableBiometrics();
    if (types.contains(BiometricType.face) ||
        types.contains(BiometricType.iris)) {
      return 'face';
    }
    if (types.contains(BiometricType.fingerprint) ||
        types.contains(BiometricType.strong) ||
        types.contains(BiometricType.weak)) {
      return 'fingerprint';
    }
    return 'generic';
  }

  Future<String> biometricLabel() async {
    switch (await biometricKind()) {
      case 'face':
        return 'Face ID';
      case 'fingerprint':
        return 'Fingerprint';
      default:
        return 'Biometrics';
    }
  }

  /// Enable only after a successful device biometric prompt.
  Future<bool> enableBiometricUnlock({
    String reason = 'Confirm biometrics to unlock FinTrack',
  }) async {
    if (!await canCheckBiometrics()) return false;
    final ok = await authenticateBiometric(reason: reason);
    if (!ok) return false;
    await setBiometricEnabled(true);
    return true;
  }

  Future<bool> authenticateBiometric({
    String reason = 'Unlock FinTrack',
  }) async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      if (!supported) return false;
      return await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );
    } on PlatformException {
      return false;
    }
  }

  Future<void> setLocked(bool locked) async {
    await _storage.write(key: _lockedKey, value: locked ? 'true' : 'false');
  }

  Future<bool> isLocked() async {
    final has = await hasPin();
    if (!has) return false;
    return (await _storage.read(key: _lockedKey)) != 'false';
  }

  String _hash(String pin, String salt) {
    final bytes = utf8.encode('$salt::$pin::fintrack');
    return sha256.convert(bytes).toString();
  }
}
