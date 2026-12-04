import 'package:google_sign_in/google_sign_in.dart';

/// Google Sign-In → ID token for SaaS `/api/app/google`.
class GoogleSignInService {
  static bool _ready = false;

  Future<void> _ensureInitialized() async {
    if (_ready) return;
    await GoogleSignIn.instance.initialize(
      // Web client ID from Firebase project (required for idToken on Android).
      serverClientId:
          '647562526203-k4gt79h5vppttqrrvrmjk4pk1vuiaunm.apps.googleusercontent.com',
    );
    _ready = true;
  }

  Future<String> getIdToken() async {
    await _ensureInitialized();
    try {
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: const ['email', 'profile'],
      );
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw StateError('No Google ID token returned');
      }
      return idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw StateError('Google sign-in cancelled');
      }
      throw StateError(e.description ?? e.code.name);
    }
  }

  Future<void> signOut() async {
    await _ensureInitialized();
    await GoogleSignIn.instance.signOut();
  }
}
