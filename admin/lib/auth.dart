import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Firebase Authentication uses email addresses. The personal console also
/// accepts a short username such as `superadmin`, mapped to a private alias
/// domain. No password or credential is stored in source code.
String resolveAdminLoginIdentifier(String input) {
  final value = input.trim();
  if (value.contains('@')) return value;
  if (RegExp(r'^[a-z0-9._-]{3,64}$').hasMatch(value)) {
    return '$value@monerbondhu.local';
  }
  return value;
}

bool isValidAdminLoginIdentifier(String input) {
  final value = input.trim();
  if (value.contains('@')) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
  }
  return RegExp(r'^[a-z0-9._-]{3,64}$').hasMatch(value);
}

enum AdminRole {
  superAdmin,
  contentAdmin,
  professionalVerifier,
  pharmacyAdmin,
  supportAdmin,
}

AdminRole? adminRoleFromName(String value) {
  for (final role in AdminRole.values) {
    if (role.name == value) return role;
  }
  return null;
}

Set<AdminRole> parseAdminRoles(Object? value) {
  final rawRoles = value is Iterable ? value : <Object?>[value];
  return rawRoles
      .whereType<String>()
      .map(adminRoleFromName)
      .whereType<AdminRole>()
      .toSet();
}

@immutable
class AuthAccount {
  const AuthAccount({required this.uid, this.email});

  final String uid;
  final String? email;
}

@immutable
class AdminDirectoryEntry {
  const AdminDirectoryEntry({
    required this.exists,
    required this.active,
    required this.roles,
    this.mustChangePassword = false,
  });

  final bool exists;
  final bool active;
  final Set<AdminRole> roles;
  final bool mustChangePassword;
}

class AdminAuthException implements Exception {
  const AdminAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class AdminAuthGateway {
  Stream<AuthAccount?> get accounts;

  Future<void> signIn(String email, String password);

  Future<void> signInWithGoogle();

  Future<void> sendPasswordReset(String email);

  Future<Set<AdminRole>> readClaimRoles(AuthAccount account);

  Stream<AdminDirectoryEntry?> watchAdminUser(String uid);

  /// True when this account owns a doctor profile. Used to route the same
  /// sign-in form to the doctor portal instead of denying access.
  Future<bool> hasDoctorProfile(String uid);

  Future<void> changePassword(AuthAccount account, String newPassword);

  Future<void> signOut();
}

class FirebaseAdminAuthGateway implements AdminAuthGateway {
  FirebaseAdminAuthGateway._(this._auth, this._firestore);

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  static Future<FirebaseAdminAuthGateway> create({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  }) async {
    final resolvedAuth = auth ?? FirebaseAuth.instance;
    await resolvedAuth.setPersistence(Persistence.LOCAL);
    return FirebaseAdminAuthGateway._(
      resolvedAuth,
      firestore ?? FirebaseFirestore.instance,
    );
  }

  @override
  Stream<AuthAccount?> get accounts => _auth.idTokenChanges().map(
    (user) =>
        user == null ? null : AuthAccount(uid: user.uid, email: user.email),
  );

  @override
  Future<void> signIn(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: resolveAdminLoginIdentifier(email),
        password: password,
      );
    } on FirebaseAuthException catch (error) {
      throw AdminAuthException(_friendlyMessage(error));
    }
  }

  @override
  Future<void> signInWithGoogle() async {
    try {
      final provider = GoogleAuthProvider();
      if (kIsWeb) {
        await _auth.signInWithPopup(provider);
      } else {
        await _auth.signInWithProvider(provider);
      }
    } on FirebaseAuthException catch (error) {
      throw AdminAuthException(_friendlyMessage(error));
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      throw AdminAuthException(_friendlyMessage(error));
    }
  }

  @override
  Future<Set<AdminRole>> readClaimRoles(AuthAccount account) async {
    final user = _auth.currentUser;
    if (user == null || user.uid != account.uid) return const <AdminRole>{};
    final token = await user.getIdTokenResult(true);
    return parseAdminRoles(token.claims?['roles']);
  }

  @override
  Stream<AdminDirectoryEntry?> watchAdminUser(String uid) {
    return _firestore.collection('adminUsers').doc(uid).snapshots().map((doc) {
      if (!doc.exists) {
        return const AdminDirectoryEntry(
          exists: false,
          active: false,
          roles: <AdminRole>{},
        );
      }
      final data = doc.data() ?? const <String, dynamic>{};
      return AdminDirectoryEntry(
        exists: true,
        active: data['active'] == true,
        roles: parseAdminRoles(data['roles']),
        mustChangePassword: data['mustChangePassword'] == true,
      );
    });
  }

  @override
  Future<bool> hasDoctorProfile(String uid) async {
    try {
      final snapshot = await _firestore
          .collection('professionals')
          .doc(uid)
          .get();
      return snapshot.exists && snapshot.data()?['userId'] == uid;
    } on FirebaseException {
      // A missing document or a denied read both mean "not a doctor".
      return false;
    }
  }

  @override
  Future<void> changePassword(AuthAccount account, String newPassword) async {
    final user = _auth.currentUser;
    if (user == null || user.uid != account.uid) {
      throw const AdminAuthException(
        'Please sign in again before changing the password.',
      );
    }
    try {
      await user.updatePassword(newPassword);
      await _firestore.collection('adminUsers').doc(account.uid).update({
        'mustChangePassword': false,
      });
    } on FirebaseAuthException catch (error) {
      throw AdminAuthException(_friendlyMessage(error));
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  static String _friendlyMessage(FirebaseAuthException error) {
    return switch (error.code) {
      'invalid-email' => 'Enter a valid email address.',
      'user-disabled' => 'This account has been disabled.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' => 'The email or password is incorrect.',
      'too-many-requests' => 'Too many attempts. Please try again later.',
      'network-request-failed' =>
        'A network connection is required. Please try again.',
      'popup-closed-by-user' ||
      'cancelled-popup-request' => 'Google sign-in was cancelled.',
      'popup-blocked' => 'The browser blocked Google sign-in. Allow pop-ups for this admin site.',
      'operation-not-allowed' =>
        'Google sign-in is not enabled in Firebase Authentication.',
      'unauthorized-domain' =>
        'Add this admin domain to Firebase Authentication authorized domains.',
      _ => error.message ?? 'Authentication failed. Please try again.',
    };
  }
}

enum SessionStatus {
  initializing,
  unauthenticated,
  authenticating,
  checkingAccess,
  authenticated,
  accessDenied,
  doctorPortal,
}

class AdminSession extends ChangeNotifier {
  AdminSession({required this._gateway}) {
    _accountSubscription = _gateway.accounts.listen(
      _onAccount,
      onError: _onAuthenticationError,
    );
  }

  final AdminAuthGateway _gateway;
  late final StreamSubscription<AuthAccount?> _accountSubscription;
  StreamSubscription<AdminDirectoryEntry?>? _directorySubscription;
  int _revision = 0;
  bool _hadAccount = false;
  bool _explicitSignOut = false;
  bool _disposed = false;

  SessionStatus _status = SessionStatus.initializing;
  AuthAccount? _account;
  Set<AdminRole> _roles = const <AdminRole>{};
  bool _mustChangePassword = false;
  String? _message;

  SessionStatus get status => _status;
  AuthAccount? get account => _account;
  Set<AdminRole> get roles => _roles;
  String? get message => _message;
  bool get isAuthenticated => _status == SessionStatus.authenticated;
  bool get isDoctor => _status == SessionStatus.doctorPortal;
  bool get mustChangePassword => isAuthenticated && _mustChangePassword;

  Future<void> changePassword(String newPassword) async {
    final account = _account;
    if (account == null) {
      throw const AdminAuthException('Please sign in again.');
    }
    await _gateway.changePassword(account, newPassword);
    _mustChangePassword = false;
    notifyListeners();
  }

  Future<void> signIn(String email, String password) async {
    _explicitSignOut = false;
    _status = SessionStatus.authenticating;
    _message = null;
    notifyListeners();
    try {
      await _gateway.signIn(email, password);
    } catch (error) {
      _status = SessionStatus.unauthenticated;
      _message = error.toString();
      notifyListeners();
    }
  }

  Future<void> signInWithGoogle() async {
    _explicitSignOut = false;
    _status = SessionStatus.authenticating;
    _message = null;
    notifyListeners();
    try {
      await _gateway.signInWithGoogle();
    } catch (error) {
      _status = SessionStatus.unauthenticated;
      _message = error.toString();
      notifyListeners();
    }
  }

  Future<void> sendPasswordReset(String email) =>
      _gateway.sendPasswordReset(email);

  Future<void> signOut() async {
    _explicitSignOut = true;
    _hadAccount = false;
    ++_revision;
    await _directorySubscription?.cancel();
    _status = SessionStatus.unauthenticated;
    _account = null;
    _roles = const <AdminRole>{};
    _message = null;
    notifyListeners();
    try {
      await _gateway.signOut();
    } catch (error) {
      _message = 'Sign-out could not be confirmed: $error';
      notifyListeners();
    }
  }

  Future<void> _onAccount(AuthAccount? account) async {
    final revision = ++_revision;
    await _directorySubscription?.cancel();
    _directorySubscription = null;

    if (account == null) {
      final expired = _hadAccount && !_explicitSignOut;
      _hadAccount = false;
      _account = null;
      _roles = const <AdminRole>{};
      if (_status != SessionStatus.accessDenied) {
        _status = SessionStatus.unauthenticated;
        _message = expired
            ? 'Your session expired or was signed out. Please sign in again.'
            : _explicitSignOut
            ? null
            : _message;
      }
      _explicitSignOut = false;
      notifyListeners();
      return;
    }

    _hadAccount = true;
    _explicitSignOut = false;
    _account = account;
    _roles = const <AdminRole>{};
    _message = null;
    _status = SessionStatus.checkingAccess;
    notifyListeners();

    try {
      final claimRoles = await _gateway.readClaimRoles(account);
      if (revision != _revision) return;
      final firstSnapshot = Completer<void>();
      _directorySubscription = _gateway
          .watchAdminUser(account.uid)
          .listen(
            (entry) {
              if (revision != _revision) return;
              _applyDirectoryEntry(entry, claimRoles, revision);
              if (!firstSnapshot.isCompleted) firstSnapshot.complete();
            },
            onError: (Object error) {
              if (revision != _revision) return;
              unawaited(
                _denyAccess(
                  'Admin access could not be verified. Please try again.',
                  revision,
                ),
              );
              if (!firstSnapshot.isCompleted) firstSnapshot.complete();
            },
          );
      await firstSnapshot.future;
    } catch (_) {
      if (revision == _revision) {
        await _denyAccess(
          'Admin access could not be verified. Check your connection and try again.',
          revision,
        );
      }
    }
  }

  void _applyDirectoryEntry(
    AdminDirectoryEntry? entry,
    Set<AdminRole> claimRoles,
    int revision,
  ) {
    if (entry != null && entry.exists) {
      if (!entry.active || entry.roles.isEmpty) {
        unawaited(
          _denyAccess(
            'This account has no active privileged admin access.',
            revision,
          ),
        );
        return;
      }
      _mustChangePassword = entry.mustChangePassword;
      _authorize(entry.roles);
      return;
    }
    if (claimRoles.isEmpty) {
      final account = _account;
      if (account == null) {
        unawaited(_denyAccess('Sign in again.', revision));
        return;
      }
      unawaited(_resolveDoctorAccess(account, revision));
      return;
    }
    _authorize(claimRoles);
  }

  // A signed-in account with no admin role may still be a doctor. Doctors are
  // never granted admin access; they are routed to their own portal.
  Future<void> _resolveDoctorAccess(AuthAccount account, int revision) async {
    var isDoctor = false;
    try {
      isDoctor = await _gateway.hasDoctorProfile(account.uid);
    } catch (_) {
      isDoctor = false;
    }
    if (revision != _revision) return;
    if (isDoctor) {
      _roles = const <AdminRole>{};
      _mustChangePassword = false;
      _status = SessionStatus.doctorPortal;
      _message = null;
      notifyListeners();
      return;
    }
    await _denyAccess(
      'This account has no privileged admin access. Contact a super admin.',
      revision,
    );
  }

  void _authorize(Set<AdminRole> roles) {
    _roles = Set<AdminRole>.unmodifiable(roles);
    _status = SessionStatus.authenticated;
    _message = null;
    notifyListeners();
  }

  Future<void> _denyAccess(String message, int revision) async {
    if (revision != _revision) return;
    _roles = const <AdminRole>{};
    _status = SessionStatus.accessDenied;
    _message = message;
    notifyListeners();
    try {
      await _gateway.signOut();
    } catch (_) {
      // The denied state remains closed even if remote sign-out fails.
    }
  }

  void _onAuthenticationError(Object error) {
    _status = SessionStatus.unauthenticated;
    _account = null;
    _roles = const <AdminRole>{};
    _message = 'Authentication is unavailable: $error';
    notifyListeners();
  }

  @override
  void notifyListeners() {
    // A gateway callback can land after the widget tree is gone; dropping the
    // notification is safer than asserting inside a disposed ChangeNotifier.
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_revision;
    unawaited(_accountSubscription.cancel());
    unawaited(_directorySubscription?.cancel());
    super.dispose();
  }
}
