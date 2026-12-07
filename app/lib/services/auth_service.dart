import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';

SupabaseClient get supabaseClient => Supabase.instance.client;

/// Sesi aktif. Stream langsung dari Supabase, jadi login/logout/refresh
/// otomatis memperbarui UI tanpa membungkus ulang state.
final authUserProvider = StreamProvider<User?>((ref) {
  return supabaseClient.auth.onAuthStateChange.map(
    (state) => state.session?.user,
  );
});

final authControllerProvider = Provider<AuthController>(
  (_) => AuthController(),
);

class AuthController {
  Future<void> signIn(String email, String password) async {
    await supabaseClient.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  /// Mengembalikan true bila Supabase meminta konfirmasi email, sehingga
  /// sesi belum aktif dan pengguna harus membuka tautan di inbox.
  Future<bool> signUp(String email, String password) async {
    final response = await supabaseClient.auth.signUp(
      email: email.trim(),
      password: password,
    );
    return response.session == null;
  }

  Future<void> signInWithGoogle() async {
    // Web tetap memakai redirect OAuth; Android memakai Google Sign-In native
    // sehingga tidak ada browser atau deep link yang terlibat.
    if (kIsWeb) {
      await supabaseClient.auth.signInWithOAuth(OAuthProvider.google);
      return;
    }

    if (AppConfig.googleWebClientId.isEmpty) {
      throw const GoogleSignInConfigError();
    }

    await _ensureGoogleInitialized();
    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const GoogleSignInConfigError();
    }
    await supabaseClient.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
    );
  }

  static Future<void>? _googleInit;

  Future<void> _ensureGoogleInitialized() async {
    final pending = _googleInit ??= GoogleSignIn.instance.initialize(
      serverClientId: AppConfig.googleWebClientId,
    );
    try {
      await pending;
    } catch (_) {
      _googleInit = null;
      rethrow;
    }
  }

  Future<void> signOut() => supabaseClient.auth.signOut();
}

/// Client ID Google belum diisi lewat `--dart-define`.
class GoogleSignInConfigError implements Exception {
  const GoogleSignInConfigError();
}

/// Supabase mengirim pesan Inggris; layar auth memakai teks Indonesia.
String authErrorMessage(Object error) {
  if (error is GoogleSignInConfigError) {
    return 'Login Google belum dikonfigurasi. Isi GOOGLE_WEB_CLIENT_ID saat build.';
  }
  if (error is GoogleSignInException) {
    switch (error.code) {
      case GoogleSignInExceptionCode.canceled:
        return 'Login Google dibatalkan.';
      case GoogleSignInExceptionCode.clientConfigurationError:
        return 'Client ID atau SHA-1 Android belum cocok.';
      case GoogleSignInExceptionCode.providerConfigurationError:
        return 'Google Play Services tidak tersedia atau perlu diperbarui.';
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'Jendela Google tidak dapat dibuka. Coba lagi.';
      default:
        return error.description ?? 'Login Google gagal. Coba lagi.';
    }
  }
  if (error is AuthException) {
    switch (error.code) {
      case 'invalid_credentials':
        return 'Email atau kata sandi salah.';
      case 'email_not_confirmed':
        return 'Email belum dikonfirmasi. Buka tautan di inbox Anda.';
      case 'user_already_exists':
      case 'email_exists':
        return 'Email sudah terdaftar. Masuk saja.';
      case 'weak_password':
        return 'Kata sandi terlalu lemah. Gunakan minimal 6 karakter.';
      case 'over_email_send_rate_limit':
        return 'Terlalu banyak permintaan email. Coba lagi nanti.';
      case 'provider_disabled':
        return 'Login Google belum diaktifkan di server.';
      default:
        return error.message;
    }
  }
  return 'Tidak dapat menghubungi server. Periksa koneksi internet.';
}
