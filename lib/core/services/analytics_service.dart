import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Thin Firebase Analytics wrapper. Safe no-op if Firebase fails to init.
class AnalyticsService {
  AnalyticsService._();
  static final AnalyticsService instance = AnalyticsService._();

  FirebaseAnalytics? _analytics;
  bool _ready = false;

  Future<void> init() async {
    try {
      await Firebase.initializeApp();
      _analytics = FirebaseAnalytics.instance;
      await _analytics!.setAnalyticsCollectionEnabled(true);
      _ready = true;
      await logAppOpen();
    } catch (e, st) {
      _ready = false;
      debugPrint('Firebase init skipped: $e\n$st');
    }
  }

  Future<void> logAppOpen() async {
    if (!_ready) return;
    await _analytics?.logAppOpen();
  }

  Future<void> logEvent(String name, [Map<String, Object>? params]) async {
    if (!_ready) return;
    await _analytics?.logEvent(name: name, parameters: params);
  }

  Future<void> logLogin({String method = 'email'}) async {
    if (!_ready) return;
    await _analytics?.logLogin(loginMethod: method);
  }

  Future<void> logCloudSync({required int wallets, required int transactions}) {
    return logEvent('cloud_sync', {
      'wallets': wallets,
      'transactions': transactions,
    });
  }
}
