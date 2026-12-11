import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import 'forgot_password_page.dart';
import 'hris_home.dart';
import 'register_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.apiClient,
    required this.authService,
    required this.notificationService,
    required this.firestoreService,
  });

  final HrisApiClient apiClient;
  final HrisAuthService authService;
  final HrisNotificationService notificationService;
  final HrisFirestoreService firestoreService;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController(text: 'hr@hris.local');
  final _passwordController = TextEditingController(text: 'hr123');
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _obscurePassword = true;
  bool? _serverOnline;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _checkBackendHealth();
  }

  Future<void> _checkBackendHealth() async {
    final ok = await widget.apiClient.checkHealth();
    if (mounted) {
      setState(() => _serverOnline = ok);
    }
  }

  void _fillDemoAccount(String email, String password) {
    setState(() {
      _emailController.text = email;
      _passwordController.text = password;
      _errorMessage = null;
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _navigateToHome(UserSession session) async {
    await widget.notificationService.initializeForUser(
      email: session.email,
      uid: session.uid,
    );
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => HRISHome(
          apiClient: widget.apiClient,
          authService: widget.authService,
          notificationService: widget.notificationService,
          firestoreService: widget.firestoreService,
          session: session,
        ),
      ),
    );
  }

  Future<void> _handleLogin() async {
    final identifier = _emailController.text.trim();
    final password = _passwordController.text;
    if (identifier.isEmpty || password.isEmpty) {
      setState(
        () => _errorMessage = 'Email atau username dan kata sandi wajib diisi.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final session = await widget.authService.signInWithEmail(
        identifier: identifier,
        password: password,
      );
      await _navigateToHome(session);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleGoogleLogin() async {
    setState(() {
      _isGoogleLoading = true;
      _errorMessage = null;
    });

    try {
      final session = await widget.authService.signInWithGoogle();
      await _navigateToHome(session);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) {
        setState(() => _isGoogleLoading = false);
      }
    }
  }

  Future<void> _openRegister() async {
    final session = await Navigator.push<UserSession>(
      context,
      MaterialPageRoute(
        builder: (_) => RegisterPage(authService: widget.authService),
      ),
    );
    if (session != null && mounted) {
      await _navigateToHome(session);
    }
  }

  void _openForgotPassword() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ForgotPasswordPage(
          authService: widget.authService,
          initialEmail: _emailController.text.contains('@')
              ? _emailController.text.trim()
              : '',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final busy = _isLoading || _isGoogleLoading;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      height: 68,
                      width: 68,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.navy,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(
                        Icons.groups_rounded,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'HRIS MOBILE',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Prediksi Turnover & Retensi Karyawan',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Email / Username',
                              prefixIcon: Icon(Icons.mail_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => busy ? null : _handleLogin(),
                            decoration: InputDecoration(
                              labelText: 'Kata sandi',
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                                tooltip: _obscurePassword
                                    ? 'Tampilkan kata sandi'
                                    : 'Sembunyikan kata sandi',
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: busy ? null : _openForgotPassword,
                              child: const Text('Lupa kata sandi?'),
                            ),
                          ),
                          if (_errorMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.red.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: AppColors.red.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  color: AppColors.red,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          FilledButton(
                            onPressed: busy ? null : _handleLogin,
                            child: _isLoading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('MASUK'),
                          ),
                          const SizedBox(height: 16),
                          const Row(
                            children: [
                              Expanded(child: Divider()),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12),
                                child: Text(
                                  'atau',
                                  style: TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                              Expanded(child: Divider()),
                            ],
                          ),
                          const SizedBox(height: 16),
                          OutlinedButton.icon(
                            onPressed: busy ? null : _handleGoogleLogin,
                            icon: _isGoogleLoading
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.g_mobiledata_rounded,
                                    size: 26,
                                    color: AppColors.blue,
                                  ),
                            label: const Text('Masuk dengan Google'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: const Icon(
                          Icons.admin_panel_settings_outlined,
                          size: 16,
                          color: AppColors.navy,
                        ),
                        label: const Text('Admin Sistem'),
                        onPressed: busy
                            ? null
                            : () => _fillDemoAccount(
                                  'admin@hris.local',
                                  'admin123',
                                ),
                      ),
                      ActionChip(
                        avatar: const Icon(
                          Icons.badge_outlined,
                          size: 16,
                          color: AppColors.blue,
                        ),
                        label: const Text('Staf HR'),
                        onPressed: busy
                            ? null
                            : () => _fillDemoAccount(
                                  'hr@hris.local',
                                  'hr123',
                                ),
                      ),
                      ActionChip(
                        avatar: const Icon(
                          Icons.manage_accounts_outlined,
                          size: 16,
                          color: AppColors.green,
                        ),
                        label: const Text('Manajer HR'),
                        onPressed: busy
                            ? null
                            : () => _fillDemoAccount(
                                  'manajer@hris.local',
                                  'manajer123',
                                ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        'Belum punya akun?',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      TextButton(
                        onPressed: busy ? null : _openRegister,
                        child: const Text('Daftar Akun'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _serverOnline == true
                            ? Icons.cloud_done_outlined
                            : _serverOnline == false
                                ? Icons.cloud_off_rounded
                                : Icons.sync_rounded,
                        size: 14,
                        color: _serverOnline == true
                            ? AppColors.green
                            : _serverOnline == false
                                ? AppColors.red
                                : AppColors.textMuted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _serverOnline == true
                            ? 'Backend API terhubung'
                            : _serverOnline == false
                                ? 'Backend API belum merespons'
                                : 'Memeriksa koneksi server...',
                        style: TextStyle(
                          fontSize: 12,
                          color: _serverOnline == true
                              ? AppColors.green
                              : _serverOnline == false
                                  ? AppColors.red
                                  : AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
