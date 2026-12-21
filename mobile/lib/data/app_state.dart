import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'local_store.dart';

abstract interface class CredentialStore {
  Future<String?> read(String email);
  Future<void> write(String email, String value);
  Future<void> delete(String email);
}

final class SecureCredentialStore implements CredentialStore {
  const SecureCredentialStore();

  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String email) => _storage.read(key: 'account_$email');

  @override
  Future<void> write(String email, String value) {
    return _storage.write(key: 'account_$email', value: value);
  }

  @override
  Future<void> delete(String email) => _storage.delete(key: 'account_$email');
}

final class MemoryCredentialStore implements CredentialStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String email) async => values[email];

  @override
  Future<void> write(String email, String value) async {
    values[email] = value;
  }

  @override
  Future<void> delete(String email) async {
    values.remove(email);
  }
}

final class AppState extends ChangeNotifier {
  AppState({required LocalStore store, required CredentialStore credentials})
    : _store = store,
      _credentials = credentials;

  factory AppState.local(LocalStore store) {
    return AppState(store: store, credentials: const SecureCredentialStore());
  }

  factory AppState.preview({LocalStore? store, CredentialStore? credentials}) {
    final state = AppState(
      store: store ?? MemoryStore(),
      credentials: credentials ?? MemoryCredentialStore(),
    );
    state._isLoading = false;
    return state;
  }

  final LocalStore _store;
  final CredentialStore _credentials;

  static const notificationKeys = [
    'mood_reminder',
    'audio_reminder',
    'appointment_reminder',
    'weekly_report',
  ];

  static const _notificationDefaults = {
    'mood_reminder': true,
    'audio_reminder': false,
    'appointment_reminder': true,
    'weekly_report': true,
  };

  bool _isLoading = true;
  bool _languageSelected = false;
  bool _onboardingComplete = false;
  bool _isAuthenticated = false;
  bool _isGuest = false;
  bool _busy = false;
  String _language = 'bn';
  String? _name;
  String? _email;
  DateTime? _createdAt;
  final Map<String, bool> _notifications = Map.of(_notificationDefaults);

  bool get isLoading => _isLoading;
  bool get languageSelected => _languageSelected;
  bool get onboardingComplete => _onboardingComplete;
  bool get isAuthenticated => _isAuthenticated;
  bool get isGuest => _isGuest;
  bool get busy => _busy;
  String get language => _language;
  String? get email => _email;
  DateTime? get createdAt => _createdAt;
  String get displayName {
    if (_isGuest) return _language == 'bn' ? 'অতিথি' : 'Guest';
    return _name ?? '';
  }

  String get initials {
    if (_isGuest) return '?';
    final source = (_name ?? '').trim();
    if (source.isEmpty) return '?';
    final parts = source.split(RegExp(r'\s+'));
    final first = parts.first.substring(0, 1);
    final last = parts.length > 1 ? parts.last.substring(0, 1) : '';
    return (first + last).toUpperCase();
  }

  bool notificationEnabled(String key) => _notifications[key] ?? false;

  Future<void> initialize() async {
    _language = _store.getString('language') ?? 'bn';
    _languageSelected = _store.getString('language_selected') == 'true';
    _onboardingComplete = _store.getString('onboarding_complete') == 'true';
    for (final key in notificationKeys) {
      final stored = _store.getString('notif_$key');
      if (stored != null) _notifications[key] = stored == 'true';
    }
    final session = _store.getString('session');
    if (session != null) {
      _isAuthenticated = true;
      _isGuest = session == 'guest';
      _name = _store.getString('profile_name');
      _email = _store.getString('profile_email');
      _createdAt = DateTime.tryParse(
        _store.getString('profile_created_at') ?? '',
      );
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> setLanguage(String value, {bool markSelected = false}) async {
    if (value != 'bn' && value != 'en') return;
    _language = value;
    if (markSelected) _languageSelected = true;
    notifyListeners();
    try {
      await _store.setString('language', value);
      if (markSelected) {
        await _store.setString('language_selected', 'true');
      }
    } catch (_) {
      // The language switch applies for this session even if the write fails.
    }
  }

  Future<void> completeOnboarding() async {
    _onboardingComplete = true;
    notifyListeners();
    try {
      await _store.setString('onboarding_complete', 'true');
    } catch (_) {
      // Onboarding stays completed for this session even if the write fails.
    }
  }

  Future<String?> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    _setBusy(true);
    try {
      if (await _credentials.read(normalizedEmail) != null) return 'exists';
      final salt = _randomSalt();
      final createdAt = DateTime.now();
      final account = {
        'name': name.trim(),
        'salt': salt,
        'hash': _passwordHash(password, salt),
        'createdAt': createdAt.toIso8601String(),
      };
      await _credentials.write(normalizedEmail, jsonEncode(account));
      await _saveSession(
        name: name.trim(),
        email: normalizedEmail,
        guest: false,
        createdAt: createdAt,
      );
      return null;
    } catch (_) {
      return 'storage';
    } finally {
      _setBusy(false);
    }
  }

  Future<String?> login({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    _setBusy(true);
    try {
      final raw = await _credentials.read(normalizedEmail);
      if (raw == null) return 'invalid';
      final account = jsonDecode(raw) as Map<String, dynamic>;
      final salt = account['salt'] as String;
      final expected = account['hash'] as String;
      final actual = _passwordHash(password, salt);
      if (!_secureEquals(actual, expected)) return 'invalid';
      await _saveSession(
        name: account['name'] as String,
        email: normalizedEmail,
        guest: false,
        createdAt: DateTime.tryParse(account['createdAt'] as String? ?? ''),
      );
      return null;
    } catch (_) {
      return 'invalid';
    } finally {
      _setBusy(false);
    }
  }

  Future<String?> continueAsGuest() async {
    _setBusy(true);
    try {
      await _saveSession(name: null, email: null, guest: true);
      return null;
    } catch (_) {
      return 'storage';
    } finally {
      _setBusy(false);
    }
  }

  Future<String?> updateProfile({required String name}) async {
    final trimmed = name.trim();
    if (trimmed.length < 2) return 'invalid';
    _setBusy(true);
    try {
      _name = trimmed;
      await _store.setString('profile_name', trimmed);
      final email = _email;
      if (email != null) {
        final raw = await _credentials.read(email);
        if (raw != null) {
          final account = jsonDecode(raw) as Map<String, dynamic>;
          account['name'] = trimmed;
          await _credentials.write(email, jsonEncode(account));
        }
      }
      notifyListeners();
      return null;
    } catch (_) {
      return 'storage';
    } finally {
      _setBusy(false);
    }
  }

  Future<void> setNotification(String key, bool value) async {
    if (!_notificationDefaults.containsKey(key)) return;
    _notifications[key] = value;
    notifyListeners();
    try {
      await _store.setString('notif_$key', value ? 'true' : 'false');
    } catch (_) {
      // The preference applies for this session even if the write fails.
    }
  }

  Future<void> logout() async {
    _setBusy(true);
    try {
      await _clearSession();
      notifyListeners();
    } finally {
      _setBusy(false);
    }
  }

  Future<void> deleteAccount() async {
    final email = _email;
    if (email != null) {
      try {
        await _credentials.delete(email);
      } catch (_) {
        // The device credential may already be missing; local cleanup continues.
      }
    }
    for (final key in notificationKeys) {
      try {
        await _store.remove('notif_$key');
      } catch (_) {
        // Best-effort cleanup: a failed removal must not block deletion.
      }
    }
    for (final key in notificationKeys) {
      _notifications[key] = _notificationDefaults[key]!;
    }
    try {
      await _clearSession();
    } catch (_) {
      // In-memory state is still cleared below so the user is signed out.
    }
    _isAuthenticated = false;
    _isGuest = false;
    _name = null;
    _email = null;
    _createdAt = null;
    notifyListeners();
  }

  Future<void> _clearSession() async {
    await _store.remove('session');
    await _store.remove('profile_name');
    await _store.remove('profile_email');
    await _store.remove('profile_created_at');
    _isAuthenticated = false;
    _isGuest = false;
    _name = null;
    _email = null;
    _createdAt = null;
  }

  Future<void> _saveSession({
    required String? name,
    required String? email,
    required bool guest,
    DateTime? createdAt,
  }) async {
    await _store.setString('session', guest ? 'guest' : 'account');
    if (name != null) await _store.setString('profile_name', name);
    if (email != null) await _store.setString('profile_email', email);
    if (createdAt != null) {
      await _store.setString('profile_created_at', createdAt.toIso8601String());
    }
    _name = name;
    _email = email;
    _createdAt = createdAt;
    _isGuest = guest;
    _isAuthenticated = true;
    notifyListeners();
  }

  void _setBusy(bool value) {
    _busy = value;
    notifyListeners();
  }

  static String _randomSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64Encode(bytes);
  }

  static String _passwordHash(String password, String salt) {
    final hmac = Hmac(sha256, base64Decode(salt));
    return hmac.convert(utf8.encode(password)).toString();
  }

  static bool _secureEquals(String left, String right) {
    if (left.length != right.length) return false;
    var difference = 0;
    for (var index = 0; index < left.length; index++) {
      difference |= left.codeUnitAt(index) ^ right.codeUnitAt(index);
    }
    return difference == 0;
  }
}
