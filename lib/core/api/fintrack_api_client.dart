import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'cloud_session_store.dart';

class FintrackApiException implements Exception {
  FintrackApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class FintrackApiClient {
  FintrackApiClient({
    CloudSessionStore? session,
    http.Client? httpClient,
    String? baseUrl,
  })  : _session = session ?? CloudSessionStore(),
        _http = httpClient ?? http.Client(),
        _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final CloudSessionStore _session;
  final http.Client _http;
  final String _baseUrl;

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  Future<Map<String, String>> _headers({bool auth = false}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (auth) {
      final token = await _session.token;
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    return headers;
  }

  Future<dynamic> _decode(http.Response res) {
    final body = res.body.isEmpty ? null : jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) return Future.value(body);
    final error = body is Map && body['error'] is String
        ? body['error'] as String
        : 'Request failed (${res.statusCode})';
    throw FintrackApiException(error, statusCode: res.statusCode);
  }

  Future<Map<String, dynamic>> validateLicense({
    required String licenseKey,
    String? deviceId,
    String? deviceLabel,
  }) async {
    final res = await _http.post(
      _uri('/api/app/validate-license'),
      headers: await _headers(),
      body: jsonEncode({
        'licenseKey': licenseKey,
        if (deviceId != null) 'deviceId': deviceId,
        if (deviceLabel != null) 'deviceLabel': deviceLabel,
      }),
    );
    final data = await _decode(res) as Map<String, dynamic>;
    await _session.saveLicense(licenseKey);
    final org = data['organization'];
    if (org is Map && org['name'] is String) {
      await _session.saveOrganizationName(org['name'] as String);
    }
    return data;
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final res = await _http.post(
      _uri('/api/app/login'),
      headers: await _headers(),
      body: jsonEncode({
        'email': email.trim(),
        'password': password,
        // Server also accepts username via emailOrUsername.
        'emailOrUsername': email.trim(),
      }),
    );
    final data = await _decode(res) as Map<String, dynamic>;
    await _persistAuth(data, fallbackEmail: email);
    return data;
  }

  /// Create a new FinTrack account (7-day trial) from the app.
  Future<Map<String, dynamic>> signUp({
    required String name,
    required String email,
    required String password,
    String? organizationName,
    String country = 'AE',
  }) async {
    final res = await _http.post(
      _uri('/api/public/trial-signup'),
      headers: await _headers(),
      body: jsonEncode({
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        'organizationName':
            (organizationName == null || organizationName.trim().isEmpty)
                ? "$name's FinTrack"
                : organizationName.trim(),
        'country': country,
      }),
    );
    final data = await _decode(res) as Map<String, dynamic>;
    await _persistAuth(data, fallbackEmail: email);
    final license = data['licenseKey'] as String?;
    if (license != null && license.isNotEmpty) {
      await _session.saveLicense(license);
    }
    return data;
  }

  /// Google / Firebase ID token → SaaS session (+ trial signup if new).
  Future<Map<String, dynamic>> loginWithGoogle({
    required String idToken,
  }) async {
    final res = await _http.post(
      _uri('/api/app/google'),
      headers: await _headers(),
      body: jsonEncode({'idToken': idToken}),
    );
    final data = await _decode(res) as Map<String, dynamic>;
    await _persistAuth(data);
    final license = data['licenseKey'] as String?;
    if (license != null && license.isNotEmpty) {
      await _session.saveLicense(license);
    }
    return data;
  }

  Future<void> _persistAuth(
    Map<String, dynamic> data, {
    String? fallbackEmail,
  }) async {
    final token = data['token'] as String?;
    if (token == null || token.isEmpty) {
      throw FintrackApiException('Signed in but no token returned');
    }
    await _session.saveSession(
      token: token,
      email: (data['email'] as String?) ?? fallbackEmail,
      name: data['name'] as String?,
      organizationName: data['organizationName'] as String?,
    );
  }

  /// Invite a teammate into the signed-in organization.
  Future<Map<String, dynamic>> inviteMember({
    required String name,
    required String email,
    String role = 'END_USER',
  }) async {
    final res = await _http.post(
      _uri('/api/app/invite'),
      headers: await _headers(auth: true),
      body: jsonEncode({
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'role': role,
      }),
    );
    return await _decode(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> me() async {
    final res = await _http.get(
      _uri('/api/app/me'),
      headers: await _headers(auth: true),
    );
    return await _decode(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> summary() async {
    final res = await _http.get(
      _uri('/api/app/summary'),
      headers: await _headers(auth: true),
    );
    return await _decode(res) as Map<String, dynamic>;
  }

  Future<List<dynamic>> wallets() async {
    final res = await _http.get(
      _uri('/api/app/wallets'),
      headers: await _headers(auth: true),
    );
    final data = await _decode(res);
    return data is List ? data : <dynamic>[];
  }

  Future<List<dynamic>> transactions() async {
    final res = await _http.get(
      _uri('/api/app/transactions'),
      headers: await _headers(auth: true),
    );
    final data = await _decode(res);
    return data is List ? data : <dynamic>[];
  }

  Future<List<dynamic>> categories() async {
    final res = await _http.get(
      _uri('/api/app/categories'),
      headers: await _headers(auth: true),
    );
    final data = await _decode(res);
    return data is List ? data : <dynamic>[];
  }

  Future<List<dynamic>> _list(String path) async {
    final res = await _http.get(
      _uri(path),
      headers: await _headers(auth: true),
    );
    final data = await _decode(res);
    return data is List ? data : <dynamic>[];
  }

  Future<List<dynamic>> incomeSources() => _list('/api/app/income-sources');
  Future<List<dynamic>> budgets() => _list('/api/app/budgets');
  Future<List<dynamic>> savingsGoals() => _list('/api/app/savings-goals');
  Future<List<dynamic>> loans() => _list('/api/app/loans');
  Future<List<dynamic>> creditCards() => _list('/api/app/credit-cards');
  Future<List<dynamic>> personalDebts() => _list('/api/app/personal-debts');
  Future<List<dynamic>> remittances() => _list('/api/app/remittances');
  Future<List<dynamic>> bills() => _list('/api/app/bills');

  /// In-app due alerts + open dues (upcoming / overdue).
  Future<Map<String, dynamic>> notifications({bool refresh = false}) async {
    final path =
        refresh ? '/api/app/notifications?refresh=1' : '/api/app/notifications';
    final res = await _http.get(
      _uri(path),
      headers: await _headers(auth: true),
    );
    return await _decode(res) as Map<String, dynamic>;
  }

  Future<void> markNotificationsRead(List<String> ids) async {
    if (ids.isEmpty) return;
    final res = await _http.patch(
      _uri('/api/app/notifications'),
      headers: await _headers(auth: true),
      body: jsonEncode({'ids': ids, 'read': true}),
    );
    await _decode(res);
  }

  Future<Map<String, dynamic>> debtSummary() async {
    final res = await _http.get(
      _uri('/api/app/debt-summary'),
      headers: await _headers(auth: true),
    );
    return await _decode(res) as Map<String, dynamic>;
  }

  /// Soft logout: clears active session, keeps recent accounts for PIN unlock.
  Future<void> logout({bool wipeRecents = false}) async {
    if (wipeRecents) {
      await _session.clear();
    } else {
      await _session.clearActiveSession();
    }
  }

  /// Add physical cash, or withdraw from a bank into cash (deducts bank).
  Future<Map<String, dynamic>> cashOperation({
    required String action, // add | withdraw
    required double amount,
    String? bankWalletId,
    String? cashWalletId,
    String? currency,
    double? destinationAmount,
    String? description,
  }) async {
    final res = await _http.post(
      _uri('/api/app/wallets/cash'),
      headers: await _headers(auth: true),
      body: jsonEncode({
        'action': action,
        'amount': amount,
        if (bankWalletId != null) 'bankWalletId': bankWalletId,
        if (cashWalletId != null) 'cashWalletId': cashWalletId,
        if (currency != null) 'currency': currency,
        if (destinationAmount != null) 'destinationAmount': destinationAmount,
        if (description != null) 'description': description,
      }),
    );
    return await _decode(res) as Map<String, dynamic>;
  }

  /// AI tip when switching wallet/loan/transfer currency (OpenAI via SaaS).
  Future<Map<String, dynamic>> currencyGuide({
    required String fromCurrency,
    required String toCurrency,
    String? context,
    double? amountMajor,
    double? convertedAmountMajor,
    double? rate,
  }) async {
    final res = await _http.post(
      _uri('/api/app/ai/currency-guide'),
      headers: await _headers(auth: true),
      body: jsonEncode({
        'fromCurrency': fromCurrency,
        'toCurrency': toCurrency,
        if (context != null) 'context': context,
        if (amountMajor != null) 'amountMajor': amountMajor,
        if (convertedAmountMajor != null)
          'convertedAmountMajor': convertedAmountMajor,
        if (rate != null) 'rate': rate,
      }),
    );
    return await _decode(res) as Map<String, dynamic>;
  }

  /// AI autofill for loan / bill / transaction / product forms.
  Future<Map<String, dynamic>> aiAutofill({
    required String kind,
    required String prompt,
    String? preferredCurrency,
  }) async {
    final res = await _http.post(
      _uri('/api/app/ai/autofill'),
      headers: await _headers(auth: true),
      body: jsonEncode({
        'kind': kind,
        'prompt': prompt,
        if (preferredCurrency != null) 'preferredCurrency': preferredCurrency,
      }),
    );
    return await _decode(res) as Map<String, dynamic>;
  }

  /// Email a notification to the linked client account (Resend via SaaS).
  Future<void> notifyEmail({
    required String subject,
    required String title,
    required String message,
  }) async {
    final res = await _http.post(
      _uri('/api/app/notify'),
      headers: await _headers(auth: true),
      body: jsonEncode({
        'subject': subject,
        'title': title,
        'message': message,
      }),
    );
    await _decode(res);
  }

  /// Device id helper for license binding.
  static Future<String> deviceId() async {
    return 'android-${Platform.operatingSystemVersion.hashCode.abs()}';
  }
}
