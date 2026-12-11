import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

import '../models/dashboard_summary.dart';
import 'api_service.dart';

class AuthFailure implements Exception {
  AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class HrisAuthService {
  bool get isFirebaseReady;

  Future<UserSession> signInWithEmail({
    required String identifier,
    required String password,
  });

  Future<UserSession> signInWithGoogle();

  Future<UserSession> registerWithEmail({
    required String fullName,
    required String email,
    required String password,
    required String role,
  });

  Future<void> sendPasswordResetEmail(String email);

  Future<void> resendVerificationEmail();

  Future<bool> reloadEmailVerifiedStatus();

  Future<void> signOut();
}

class FirebaseHrisAuthService implements HrisAuthService {
  FirebaseHrisAuthService({
    required HrisApiClient apiClient,
    bool? firebaseReady,
  })  : _apiClient = apiClient,
        _firebaseReadyOverride = firebaseReady;

  final HrisApiClient _apiClient;
  final bool? _firebaseReadyOverride;

  @override
  bool get isFirebaseReady =>
      _firebaseReadyOverride ?? Firebase.apps.isNotEmpty;

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  Future<void> _saveUserToFirestore(UserSession session) async {
    if (!isFirebaseReady) return;
    final docId = session.uid ?? session.email;
    try {
      await _firestore.collection('users').doc(docId).set({
        'uid': session.uid ?? '',
        'username': session.username,
        'email': session.email,
        'full_name': session.fullName,
        'role': session.role,
        'email_verified': session.emailVerified,
        'auth_provider': session.authProvider,
        'last_login_at': DateTime.now().toUtc().toIso8601String(),
      }, SetOptions(merge: true));
    } catch (_) {
      // Abaikan jika Firestore rules belum dibuka saat testing lokal.
    }
  }

  String _mapFirebaseAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'Akun dengan email tersebut tidak ditemukan.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau kata sandi tidak sesuai.';
      case 'email-already-in-use':
        return 'Email sudah terdaftar. Silakan masuk atau gunakan Lupa Kata Sandi.';
      case 'weak-password':
        return 'Kata sandi terlalu lemah. Gunakan minimal 6 karakter.';
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Silakan coba beberapa saat lagi.';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah. Periksa jaringan Anda.';
      default:
        return e.message ?? 'Gagal memproses autentikasi Firebase.';
    }
  }

  @override
  Future<UserSession> signInWithEmail({
    required String identifier,
    required String password,
  }) async {
    final cleanId = identifier.trim();

    // 1. Jika Firebase aktif dan input berupa email, utamakan Firebase Authentication.
    if (isFirebaseReady && cleanId.contains('@')) {
      try {
        final cred = await _auth.signInWithEmailAndPassword(
          email: cleanId,
          password: password,
        );
        final fbUser = cred.user;
        if (fbUser != null) {
          await fbUser.reload();
          final refreshed = _auth.currentUser ?? fbUser;
          final displayName =
              refreshed.displayName?.trim().isNotEmpty == true
                  ? refreshed.displayName!.trim()
                  : cleanId.split('@').first;

          UserSession session;
          try {
            session = await _apiClient.syncFirebaseUser(
              uid: refreshed.uid,
              email: refreshed.email ?? cleanId,
              fullName: displayName,
              emailVerified: refreshed.emailVerified,
            );
          } catch (_) {
            session = UserSession(
              username: cleanId.split('@').first,
              email: refreshed.email ?? cleanId,
              fullName: displayName,
              role: 'Staf HR',
              uid: refreshed.uid,
              emailVerified: refreshed.emailVerified,
              authProvider: 'firebase_email',
            );
          }
          session = session.copyWith(
            uid: refreshed.uid,
            emailVerified: refreshed.emailVerified,
            authProvider: 'firebase_email',
          );
          await _saveUserToFirestore(session);
          return session;
        }
      } on FirebaseAuthException catch (e) {
        // Jika akun demo lokal (mis. hr@hris.local), coba autentikasi backend lokal.
        if (cleanId.endsWith('.local')) {
          return _apiClient.login(identifier: cleanId, password: password);
        }
        throw AuthFailure(_mapFirebaseAuthError(e));
      }
    }

    // 2. Fallback untuk akun demo backend (username atau *.local) saat Firebase belum dikonfigurasi.
    try {
      return await _apiClient.login(identifier: cleanId, password: password);
    } catch (e) {
      throw AuthFailure(e.toString());
    }
  }

  @override
  Future<UserSession> signInWithGoogle() async {
    if (!isFirebaseReady) {
      throw AuthFailure(
        'Firebase hanya aktif di Android dan Chrome (Web). Jalankan aplikasi di Emulator/HP Android atau Chrome (flutter run -d chrome).',
      );
    }
    try {
      UserCredential userCred;
      String? fallbackEmail;
      String? fallbackName;

      if (kIsWeb) {
        final provider = GoogleAuthProvider();
        provider.addScope('email');
        provider.addScope('profile');
        userCred = await _auth.signInWithPopup(provider);
      } else {
        final googleSignIn = GoogleSignIn(scopes: ['email', 'profile']);
        final googleUser = await googleSignIn.signIn();
        if (googleUser == null) {
          throw AuthFailure('Login dengan Google dibatalkan.');
        }
        fallbackEmail = googleUser.email;
        fallbackName = googleUser.displayName;

        final googleAuth = await googleUser.authentication;
        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );
        userCred = await _auth.signInWithCredential(credential);
      }

      final fbUser = userCred.user;
      if (fbUser == null) {
        throw AuthFailure('Gagal mendapatkan profil pengguna Google.');
      }

      final email = fbUser.email ?? fallbackEmail ?? '';
      final fullName = fbUser.displayName?.trim().isNotEmpty == true
          ? fbUser.displayName!.trim()
          : (fallbackName ?? email.split('@').first);

      UserSession session;
      try {
        session = await _apiClient.syncFirebaseUser(
          uid: fbUser.uid,
          email: email,
          fullName: fullName,
          role: 'Staf HR',
          emailVerified: fbUser.emailVerified,
        );
      } catch (_) {
        session = UserSession(
          username: email.split('@').first,
          email: email,
          fullName: fullName,
          role: 'Staf HR',
          uid: fbUser.uid,
          emailVerified: fbUser.emailVerified,
          authProvider: 'google',
        );
      }

      session = session.copyWith(
        uid: fbUser.uid,
        emailVerified: fbUser.emailVerified,
        authProvider: 'google',
      );
      await _saveUserToFirestore(session);
      return session;
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e));
    } catch (e) {
      throw AuthFailure(
        'Login Google gagal. Pastikan SHA-1 & google-services.json sudah sesuai di Firebase Console. ($e)',
      );
    }
  }

  @override
  Future<UserSession> registerWithEmail({
    required String fullName,
    required String email,
    required String password,
    required String role,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = fullName.trim();

    if (isFirebaseReady) {
      try {
        final cred = await _auth.createUserWithEmailAndPassword(
          email: cleanEmail,
          password: password,
        );
        final fbUser = cred.user;
        if (fbUser == null) {
          throw AuthFailure('Gagal membuat akun Firebase.');
        }

        await fbUser.updateDisplayName(cleanName);
        // Kirim notifikasi email verifikasi otomatis dari Firebase Auth.
        await fbUser.sendEmailVerification();

        UserSession session;
        try {
          session = await _apiClient.register(
            fullName: cleanName,
            email: cleanEmail,
            password: password,
            role: role,
            firebaseUid: fbUser.uid,
            emailVerified: fbUser.emailVerified,
          );
        } catch (_) {
          session = UserSession(
            username: cleanEmail.split('@').first,
            email: cleanEmail,
            fullName: cleanName,
            role: role,
            uid: fbUser.uid,
            emailVerified: fbUser.emailVerified,
            authProvider: 'firebase_email',
          );
        }
        session = session.copyWith(
          uid: fbUser.uid,
          emailVerified: fbUser.emailVerified,
          authProvider: 'firebase_email',
        );
        await _saveUserToFirestore(session);
        return session;
      } on FirebaseAuthException catch (e) {
        throw AuthFailure(_mapFirebaseAuthError(e));
      }
    }

    // Fallback registrasi ke backend lokal saat berjalan tanpa Firebase runtime.
    try {
      return await _apiClient.register(
        fullName: cleanName,
        email: cleanEmail,
        password: password,
        role: role,
        emailVerified: false,
      );
    } catch (e) {
      throw AuthFailure(e.toString());
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      throw AuthFailure('Masukkan alamat email yang valid.');
    }
    if (!isFirebaseReady) {
      throw AuthFailure(
        'Layanan reset kata sandi membutuhkan konfigurasi Firebase (google-services.json).',
      );
    }
    try {
      await _auth.sendPasswordResetEmail(email: cleanEmail);
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e));
    }
  }

  @override
  Future<void> resendVerificationEmail() async {
    if (!isFirebaseReady) {
      throw AuthFailure('Firebase belum aktif pada perangkat ini.');
    }
    final user = _auth.currentUser;
    if (user == null) {
      throw AuthFailure('Sesi Firebase tidak ditemukan. Silakan masuk ulang.');
    }
    if (user.emailVerified) return;
    try {
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapFirebaseAuthError(e));
    }
  }

  @override
  Future<bool> reloadEmailVerifiedStatus() async {
    if (!isFirebaseReady) return true;
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload();
    final updated = _auth.currentUser;
    final verified = updated?.emailVerified ?? false;
    if (verified && updated != null) {
      try {
        await _firestore.collection('users').doc(updated.uid).set(
          {'email_verified': true},
          SetOptions(merge: true),
        );
      } catch (_) {}
    }
    return verified;
  }

  @override
  Future<void> signOut() async {
    if (!isFirebaseReady) return;
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    try {
      await _auth.signOut();
    } catch (_) {}
  }
}
