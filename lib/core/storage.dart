import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Overridden in main() with an already-loaded instance, so reads are sync.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override sharedPreferencesProvider in main()'),
);

/// JWT pair persistence.
///
/// On web this is localStorage: acceptable for a demo client, but readable by
/// any script on the page (XSS). A production web app would keep the refresh
/// token in an httpOnly cookie instead.
class TokenStorage {
  TokenStorage(this._prefs);

  final SharedPreferences _prefs;

  static const _access = 'auth.access';
  static const _refresh = 'auth.refresh';
  static const _email = 'auth.email';

  String? get access => _prefs.getString(_access);
  String? get refresh => _prefs.getString(_refresh);
  String? get email => _prefs.getString(_email);

  Future<void> save({required String access, required String refresh, String? email}) async {
    await _prefs.setString(_access, access);
    await _prefs.setString(_refresh, refresh);
    if (email != null) await _prefs.setString(_email, email);
  }

  Future<void> clear() async {
    await _prefs.remove(_access);
    await _prefs.remove(_refresh);
    await _prefs.remove(_email);
  }
}

final tokenStorageProvider = Provider<TokenStorage>(
  (ref) => TokenStorage(ref.watch(sharedPreferencesProvider)),
);
