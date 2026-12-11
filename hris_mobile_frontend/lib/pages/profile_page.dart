import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.session,
    required this.authService,
    required this.firestoreService,
    required this.notificationService,
    required this.onSessionUpdated,
    required this.onSignedOut,
  });

  final UserSession session;
  final HrisAuthService authService;
  final HrisFirestoreService firestoreService;
  final HrisNotificationService notificationService;
  final ValueChanged<UserSession> onSessionUpdated;
  final VoidCallback onSignedOut;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late UserSession _session;
  bool _resending = false;
  bool _checking = false;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    _session = widget.session;
  }

  Future<void> _resendEmail() async {
    setState(() => _resending = true);
    try {
      await widget.authService.resendVerificationEmail();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Email verifikasi dikirim ulang ke ${_session.email}.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  Future<void> _checkStatus() async {
    setState(() => _checking = true);
    try {
      final verified = await widget.authService.reloadEmailVerifiedStatus();
      if (!mounted) return;
      final updated = _session.copyWith(emailVerified: verified);
      setState(() => _session = updated);
      widget.onSessionUpdated(updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            verified
                ? 'Email Anda sudah terverifikasi.'
                : 'Email belum terverifikasi. Silakan klik tautan di kotak masuk Anda.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _signOut() async {
    setState(() => _signingOut = true);
    await widget.authService.signOut();
    if (!mounted) return;
    Navigator.pop(context);
    widget.onSignedOut();
  }

  @override
  Widget build(BuildContext context) {
    final token = widget.notificationService.currentToken;
    final providerLabel = switch (_session.authProvider) {
      'google' => 'Firebase Auth (Google)',
      'firebase_email' => 'Firebase Auth (Email)',
      _ => 'Akun Lokal Backend',
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Profil & Akun')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: AppColors.navy,
                    foregroundColor: Colors.white,
                    child: Text(
                      _session.initials,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _session.fullName,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _session.email,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      StatusBadge(label: _session.role, color: AppColors.navy),
                      StatusBadge(
                        label: _session.emailVerified
                            ? 'Email Terverifikasi'
                            : 'Email Belum Diverifikasi',
                        color: _session.emailVerified
                            ? AppColors.green
                            : AppColors.amberDark,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (!_session.emailVerified) ...[
            const SizedBox(height: 14),
            Card(
              color: AppColors.orange.withValues(alpha: 0.08),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Verifikasi Email Diperlukan',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.amberDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Buka tautan verifikasi yang dikirim Firebase ke email Anda, lalu tekan Cek Status.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _resending ? null : _resendEmail,
                            child: Text(
                              _resending ? 'Mengirim...' : 'Kirim Ulang',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: _checking ? null : _checkStatus,
                            child: Text(
                              _checking ? 'Memeriksa...' : 'Cek Status',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          const SectionTitle('Detail Integrasi Firebase'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  InfoRow('Metode Login', providerLabel),
                  const Divider(),
                  InfoRow('Username', _session.username),
                  const Divider(),
                  InfoRow(
                    'Firebase UID',
                    _session.uid?.isNotEmpty == true ? _session.uid! : '-',
                  ),
                  const Divider(),
                  InfoRow(
                    'Notifikasi FCM',
                    token != null && token.isNotEmpty
                        ? 'Aktif (Token terdaftar)'
                        : 'Menunggu konfigurasi perangkat',
                  ),
                ],
              ),
            ),
          ),
          if (widget.firestoreService.isAvailable &&
              (_session.uid?.isNotEmpty == true || _session.email.isNotEmpty)) ...[
            const SizedBox(height: 16),
            const SectionTitle('Output Profil di Cloud Firestore'),
            StreamBuilder<Map<String, dynamic>?>(
              stream: widget.firestoreService.watchUserProfile(
                _session.uid?.isNotEmpty == true ? _session.uid! : _session.email,
              ),
              builder: (context, snapshot) {
                final data = snapshot.data;
                if (data == null) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Text(
                        'Menunggu sinkronisasi profil dari koleksi users Cloud Firestore...',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  );
                }
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const StatusBadge(
                          label: 'Live dari Firestore: users',
                          color: AppColors.green,
                        ),
                        const SizedBox(height: 10),
                        InfoRow('Nama', '${data['full_name'] ?? '-'}'),
                        const Divider(),
                        InfoRow('Peran', '${data['role'] ?? '-'}'),
                        const Divider(),
                        InfoRow(
                          'Terakhir Masuk',
                          '${data['last_login_at'] ?? data['synced_at'] ?? '-'}',
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: _signingOut ? null : _signOut,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.red,
              side: BorderSide(color: AppColors.red.withValues(alpha: 0.4)),
            ),
            icon: const Icon(Icons.logout_rounded),
            label: Text(_signingOut ? 'Keluar...' : 'Keluar dari Akun'),
          ),
        ],
      ),
    );
  }
}
