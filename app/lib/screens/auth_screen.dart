import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/padiscan_logo.dart';
import '../widgets/ui_kit.dart';

/// Gerbang akun: pengguna harus masuk agar riwayat bisa disinkronkan.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isSignUp = false;
  bool _busy = false;
  bool _obscure = true;
  String? _notice;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });

    final auth = ref.read(authControllerProvider);
    try {
      if (_isSignUp) {
        final needsConfirm = await auth.signUp(_email.text, _password.text);
        if (!mounted) return;
        setState(() {
          _notice = needsConfirm
              ? 'Akun dibuat. Buka tautan konfirmasi di email Anda, lalu masuk.'
              : null;
          if (!needsConfirm) _isSignUp = false;
        });
      } else {
        await auth.signIn(_email.text, _password.text);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider).signInWithGoogle();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppTheme.space20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(
                      children: [
                        PadiScanLogo(size: 48),
                        SizedBox(width: AppTheme.space12),
                        Text('PadiScan', style: AppTheme.display),
                      ],
                    ),
                    const SizedBox(height: AppTheme.space20),
                    Text(
                      'Masuk untuk mencadangkan riwayat pemindaian',
                      style: AppTheme.h2,
                    ),
                    const SizedBox(height: AppTheme.space8),
                    Text(
                      'Diagnosis tetap diproses di perangkat. Akun dipakai untuk '
                      'menyimpan riwayat dan gambar ke cloud agar bisa dibuka di '
                      'perangkat lain.',
                      style: AppTheme.body.copyWith(
                        color: AppTheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppTheme.space20),
                    FieldCard(
                      padding: const EdgeInsets.all(AppTheme.space16),
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon: Icon(Icons.alternate_email_rounded),
                            ),
                            validator: (value) {
                              final text = value?.trim() ?? '';
                              if (text.isEmpty || !text.contains('@')) {
                                return 'Masukkan email yang valid.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppTheme.space12),
                          TextFormField(
                            controller: _password,
                            obscureText: _obscure,
                            autofillHints: const [AutofillHints.password],
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Kata sandi',
                              prefixIcon: const Icon(
                                Icons.lock_outline_rounded,
                              ),
                              suffixIcon: IconButton(
                                tooltip: _obscure
                                    ? 'Tampilkan kata sandi'
                                    : 'Sembunyikan kata sandi',
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_rounded
                                      : Icons.visibility_off_rounded,
                                ),
                              ),
                            ),
                            validator: (value) =>
                                (value == null || value.length < 6)
                                ? 'Minimal 6 karakter.'
                                : null,
                          ),
                        ],
                      ),
                    ),
                    if (_notice != null) ...[
                      const SizedBox(height: AppTheme.space12),
                      NoteStrip(
                        tone: NoteTone.success,
                        icon: Icons.mark_email_read_rounded,
                        text: _notice!,
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: AppTheme.space12),
                      NoteStrip(
                        tone: NoteTone.danger,
                        icon: Icons.error_outline_rounded,
                        text: _error!,
                      ),
                    ],
                    const SizedBox(height: AppTheme.space16),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_isSignUp ? 'Buat akun' : 'Masuk'),
                    ),
                    const SizedBox(height: AppTheme.space8),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _isSignUp = !_isSignUp;
                              _error = null;
                              _notice = null;
                            }),
                      child: Text(
                        _isSignUp
                            ? 'Sudah punya akun? Masuk'
                            : 'Belum punya akun? Daftar',
                      ),
                    ),
                    const SizedBox(height: AppTheme.space8),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _google,
                      icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
                      label: const Text('Lanjutkan dengan Google'),
                    ),
                    const SizedBox(height: AppTheme.space16),
                    Text(
                      'Dengan masuk, riwayat dan gambar pemindaian disimpan di '
                      'server PadiScan dan hanya dapat diakses oleh akun Anda.',
                      style: AppTheme.caption,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
