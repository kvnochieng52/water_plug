import 'package:shared_preferences/shared_preferences.dart';

/// Snapshot of a signed-in session persisted across app launches.
class SavedSession {
  const SavedSession({
    required this.name,
    required this.phone,
    required this.role,
    required this.password,
    required this.token,
    this.remoteSupplierId,
  });

  final String name;
  final String phone;
  final String role;
  final String password;
  final String token;
  final int? remoteSupplierId;
}

/// Thin wrapper over SharedPreferences used to keep the user signed in
/// between app launches. Nothing sensitive beyond what SharedPreferences
/// already stores on-device — Android's app sandbox isolates the file.
class SessionStore {
  static const _kName = 'session.name';
  static const _kPhone = 'session.phone';
  static const _kRole = 'session.role';
  static const _kPassword = 'session.password';
  static const _kToken = 'session.token';
  static const _kSupplierId = 'session.remote_supplier_id';

  /// Loads the last-saved session (if any). Returns null on a fresh install
  /// or after a sign out.
  Future<SavedSession?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final phone = prefs.getString(_kPhone);
    final token = prefs.getString(_kToken);
    final role = prefs.getString(_kRole);
    final name = prefs.getString(_kName);
    final password = prefs.getString(_kPassword);
    if (phone == null ||
        token == null ||
        role == null ||
        name == null ||
        password == null) {
      return null;
    }
    return SavedSession(
      name: name,
      phone: phone,
      role: role,
      password: password,
      token: token,
      remoteSupplierId: prefs.getInt(_kSupplierId),
    );
  }

  Future<void> save(SavedSession s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kName, s.name);
    await prefs.setString(_kPhone, s.phone);
    await prefs.setString(_kRole, s.role);
    await prefs.setString(_kPassword, s.password);
    await prefs.setString(_kToken, s.token);
    if (s.remoteSupplierId != null) {
      await prefs.setInt(_kSupplierId, s.remoteSupplierId!);
    } else {
      await prefs.remove(_kSupplierId);
    }
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in [_kName, _kPhone, _kRole, _kPassword, _kToken, _kSupplierId]) {
      await prefs.remove(k);
    }
  }
}
