import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/kprit_theme.dart';
import '../../core/widgets/animated_components.dart';
import '../../providers/app_providers.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  bool _isLogin = true;
  bool _obscureLogin = true;
  bool _obscureReg = true;
  String? _errorMsg;

  final _loginFormKey = GlobalKey<FormState>();
  final _registerFormKey = GlobalKey<FormState>();

  final _loginIdCtrl = TextEditingController();
  final _loginPassCtrl = TextEditingController();

  final _regNameCtrl = TextEditingController();
  final _regStudentIdCtrl = TextEditingController();
  final _regEmailCtrl = TextEditingController();
  final _regPassCtrl = TextEditingController();
  String _regDept = 'CSE';
  String _regYear = '1st Year, Sem I';

  static const _departments = ['CSE', 'AIML', 'ECE', 'EEE', 'MECH', 'CIVIL', 'IT'];
  static const _years = [
    '1st Year, Sem I',
    '1st Year, Sem II',
    '2nd Year, Sem III',
    '2nd Year, Sem IV',
    '3rd Year, Sem V',
    '3rd Year, Sem VI',
    '4th Year, Sem VII',
    '4th Year, Sem VIII',
  ];

  @override
  void dispose() {
    _loginIdCtrl.dispose();
    _loginPassCtrl.dispose();
    _regNameCtrl.dispose();
    _regStudentIdCtrl.dispose();
    _regEmailCtrl.dispose();
    _regPassCtrl.dispose();
    super.dispose();
  }

  double _passwordStrength(String pw) {
    if (pw.isEmpty) return 0;
    double score = 0.2;
    if (pw.length >= 8) score += 0.25;
    if (RegExp(r'[A-Z]').hasMatch(pw)) score += 0.2;
    if (RegExp(r'[0-9]').hasMatch(pw)) score += 0.15;
    if (RegExp(r'[!@#\$%^&*(),.?":{}|<>]').hasMatch(pw)) score += 0.2;
    return score.clamp(0.0, 1.0);
  }

  Future<void> _handleLogin() async {
    setState(() => _errorMsg = null);
    if (!_loginFormKey.currentState!.validate()) return;

    try {
      await ref.read(authStateProvider.notifier).login(_loginIdCtrl.text, _loginPassCtrl.text);
      if (mounted) context.go('/home');
    } on ApiException catch (e) {
      if (e.statusCode == 403 && e.detail is Map && e.detail['code'] == 'EMAIL_NOT_VERIFIED') {
        final email = e.detail['email'] as String;
        final devOtp = e.detail['dev_verification_otp'] as String?;
        if (mounted) {
          await _showOtpDialog(email: email, devOtp: devOtp);
        }
        return;
      }
      setState(() => _errorMsg = e.message);
    } catch (e) {
      setState(() => _errorMsg = e.toString());
    }
  }

  Future<void> _handleRegister() async {
    setState(() => _errorMsg = null);
    if (!_registerFormKey.currentState!.validate()) return;

    try {
      final res = await ref.read(authStateProvider.notifier).register(
            fullName: _regNameCtrl.text,
            email: _regEmailCtrl.text,
            studentId: _regStudentIdCtrl.text,
            department: _regDept,
            yearSemester: _regYear,
            password: _regPassCtrl.text,
          );
      if (!mounted) return;
      await _showOtpDialog(
        email: _regEmailCtrl.text.trim(),
        devOtp: res['dev_verification_otp'] as String?,
      );
    } on ApiException catch (e) {
      setState(() => _errorMsg = e.message);
    } catch (e) {
      setState(() => _errorMsg = e.toString());
    }
  }

  Future<void> _showOtpDialog({required String email, String? devOtp}) async {
    final otpCtrl = TextEditingController(text: devOtp ?? '');
    String? dialogErr;
    bool busy = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Verify Email Address', style: KpritTypography.heading(18)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Enter the 6-digit OTP sent to $email.',
                style: KpritTypography.body(13, color: KpritColors.onSurfaceVariant),
              ),
              if (devOtp != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: KpritColors.warningContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.developer_mode, size: 18, color: KpritColors.onWarningContainer),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Dev Console OTP: $devOtp',
                          style: KpritTypography.mono(12, color: KpritColors.onWarningContainer),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: otpCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                style: KpritTypography.mono(18),
                decoration: const InputDecoration(
                  labelText: '6-Digit Verification OTP',
                  counterText: '',
                ),
              ),
              if (dialogErr != null) ...[
                const SizedBox(height: 8),
                Text(dialogErr!, style: KpritTypography.body(12, color: KpritColors.error)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      try {
                        final res = await ref
                            .read(apiClientProvider)
                            .post('/auth/resend-verification', auth: false, body: {'email': email});
                        if (res is Map && res['dev_verification_otp'] != null) {
                          otpCtrl.text = res['dev_verification_otp'] as String;
                        }
                        setDialogState(() => dialogErr = null);
                      } catch (e) {
                        setDialogState(() => dialogErr = e.toString());
                      }
                    },
              child: const Text('Resend'),
            ),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      setDialogState(() {
                        busy = true;
                        dialogErr = null;
                      });
                      try {
                        await ref.read(authStateProvider.notifier).verifyEmailOtp(email, otpCtrl.text);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) context.go('/home');
                      } catch (e) {
                        setDialogState(() {
                          busy = false;
                          dialogErr = e.toString();
                        });
                      }
                    },
              style: ElevatedButton.styleFrom(backgroundColor: KpritColors.campusOrange),
              child: busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Verify & Continue'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showForgotPasswordModal() async {
    final emailCtrl = TextEditingController();
    final otpCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    int step = 0;
    String? modalErr;
    String? devOtp;
    bool busy = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(step == 0 ? 'Reset Password' : 'Enter Reset Code', style: KpritTypography.heading(18)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                step == 0
                    ? 'Enter your registered college or personal email to receive a password reset code.'
                    : 'Enter the 6-digit code and choose a new password.',
                style: KpritTypography.body(13, color: KpritColors.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              if (step == 0)
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email Address', prefixIcon: Icon(Icons.email_outlined)),
                )
              else ...[
                if (devOtp != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text('Dev Reset OTP: $devOtp', style: KpritTypography.mono(12, color: KpritColors.warning)),
                  ),
                TextField(
                  controller: otpCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: const InputDecoration(labelText: '6-Digit Code', counterText: ''),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'New Password (min 8 chars)'),
                ),
              ],
              if (modalErr != null) ...[
                const SizedBox(height: 10),
                Text(modalErr!, style: KpritTypography.body(12, color: KpritColors.error)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: busy
                  ? null
                  : () async {
                      setModalState(() {
                        busy = true;
                        modalErr = null;
                      });
                      try {
                        final api = ref.read(apiClientProvider);
                        if (step == 0) {
                          final res = await api.post(
                            '/auth/forgot-password',
                            auth: false,
                            body: {'email': emailCtrl.text.trim()},
                          ) as Map<String, dynamic>;
                          devOtp = res['dev_reset_otp'] as String?;
                          if (devOtp != null) otpCtrl.text = devOtp!;
                          setModalState(() {
                            busy = false;
                            step = 1;
                          });
                        } else {
                          await api.post(
                            '/auth/reset-password',
                            auth: false,
                            body: {
                              'email': emailCtrl.text.trim(),
                              'otp_or_token': otpCtrl.text.trim(),
                              'new_password': passCtrl.text,
                            },
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Password reset complete. Sign in with your new password.')),
                            );
                          }
                        }
                      } catch (e) {
                        setModalState(() {
                          busy = false;
                          modalErr = e.toString();
                        });
                      }
                    },
              child: Text(step == 0 ? 'Send Code' : 'Update Password'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final strength = _passwordStrength(_regPassCtrl.text);

    return Scaffold(
      backgroundColor: KpritColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 78,
                        height: 78,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: KpritColors.surfaceCard,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: KpritColors.outlineVariant.withValues(alpha: 0.45)),
                          boxShadow: [
                            BoxShadow(
                              color: KpritColors.navy.withValues(alpha: 0.06),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Image.asset('assets/images/kprit_logo.png', fit: BoxFit.contain),
                      ),
                      const SizedBox(height: 14),
                      Text('Welcome to KPRIT', style: KpritTypography.heading(24, weight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(
                        'Sign in with your student ID, college or personal email',
                        textAlign: TextAlign.center,
                        style: KpritTypography.body(13, color: KpritColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Animated Segmented Auth Mode Switcher
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: KpritColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: KpritColors.outlineVariant.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() {
                              _isLogin = true;
                              _errorMsg = null;
                            }),
                            child: AnimatedContainer(
                              duration: reduce ? Duration.zero : KpritMotion.stateChange,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: _isLogin ? KpritColors.surfaceCard : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: _isLogin
                                    ? [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 4)]
                                    : null,
                              ),
                              child: Text(
                                'Campus Login',
                                textAlign: TextAlign.center,
                                style: KpritTypography.body(
                                  13,
                                  weight: FontWeight.w600,
                                  color: _isLogin ? KpritColors.navy : KpritColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() {
                              _isLogin = false;
                              _errorMsg = null;
                            }),
                            child: AnimatedContainer(
                              duration: reduce ? Duration.zero : KpritMotion.stateChange,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: !_isLogin ? KpritColors.surfaceCard : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: !_isLogin
                                    ? [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 4)]
                                    : null,
                              ),
                              child: Text(
                                'Create Account',
                                textAlign: TextAlign.center,
                                style: KpritTypography.body(
                                  13,
                                  weight: FontWeight.w600,
                                  color: !_isLogin ? KpritColors.navy : KpritColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  AnimatedSize(
                    duration: reduce ? Duration.zero : KpritMotion.surfaceEnter,
                    curve: KpritMotion.decelerate,
                    child: _errorMsg == null
                        ? const SizedBox.shrink()
                        : Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: KpritColors.errorContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline, color: KpritColors.onErrorContainer, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _errorMsg!,
                                    style: KpritTypography.body(12, weight: FontWeight.w500, color: KpritColors.onErrorContainer),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),

                  AnimatedSwitcher(
                    duration: reduce ? Duration.zero : KpritMotion.surfaceEnter,
                    switchInCurve: KpritMotion.decelerate,
                    child: _isLogin
                        ? Card(
                            key: const ValueKey('login_card'),
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Form(
                                key: _loginFormKey,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    TextFormField(
                                      controller: _loginIdCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Email or Student / Staff ID',
                                        hintText: 'e.g. 22K91A0542 or student@kprit.ac.in',
                                        prefixIcon: Icon(Icons.badge_outlined),
                                      ),
                                      validator: (v) => (v == null || v.trim().length < 3)
                                          ? 'Enter your Student ID or email'
                                          : null,
                                    ),
                                    const SizedBox(height: 14),
                                    TextFormField(
                                      controller: _loginPassCtrl,
                                      obscureText: _obscureLogin,
                                      decoration: InputDecoration(
                                        labelText: 'Password',
                                        prefixIcon: const Icon(Icons.lock_outline),
                                        suffixIcon: IconButton(
                                          icon: Icon(_obscureLogin ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                                          onPressed: () => setState(() => _obscureLogin = !_obscureLogin),
                                        ),
                                      ),
                                      validator: (v) => (v == null || v.isEmpty) ? 'Password is required' : null,
                                    ),
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton(
                                        onPressed: _showForgotPasswordModal,
                                        child: Text(
                                          'Forgot Password?',
                                          style: KpritTypography.body(13, weight: FontWeight.w600, color: KpritColors.royalBlue),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    KpritPressable(
                                      onTap: auth.isLoading ? null : _handleLogin,
                                      child: ElevatedButton(
                                        onPressed: auth.isLoading ? null : _handleLogin,
                                        child: auth.isLoading
                                            ? const SizedBox(
                                                height: 20,
                                                width: 20,
                                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                              )
                                            : const Text('Sign In to Campus Hub'),
                                      ),
                                    ),
                                    if (auth.demoModeEnabled) ...[
                                      const SizedBox(height: 16),
                                      const Divider(),
                                      const SizedBox(height: 8),
                                      Text(
                                        'DEMO ACCOUNTS (DEV MODE ONLY)',
                                        textAlign: TextAlign.center,
                                        style: KpritTypography.body(11, weight: FontWeight.w700, color: KpritColors.warning),
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        alignment: WrapAlignment.center,
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          ActionChip(
                                            label: const Text('Student'),
                                            onPressed: () {
                                              _loginIdCtrl.text = '22K91A0542';
                                              _loginPassCtrl.text = 'Student@123';
                                            },
                                          ),
                                          ActionChip(
                                            label: const Text('Faculty'),
                                            onPressed: () {
                                              _loginIdCtrl.text = 'faculty@kprit.ac.in';
                                              _loginPassCtrl.text = 'Faculty@123';
                                            },
                                          ),
                                          ActionChip(
                                            label: const Text('Admin'),
                                            onPressed: () {
                                              _loginIdCtrl.text = 'admin@kprit.ac.in';
                                              _loginPassCtrl.text = 'Admin@123';
                                            },
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          )
                        : Card(
                            key: const ValueKey('register_card'),
                            child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Form(
                                key: _registerFormKey,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    TextFormField(
                                      controller: _regNameCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Full Name',
                                        hintText: 'e.g. Diya Reddy',
                                        prefixIcon: Icon(Icons.person_outline),
                                      ),
                                      validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your full name' : null,
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: TextFormField(
                                            controller: _regStudentIdCtrl,
                                            textCapitalization: TextCapitalization.characters,
                                            style: KpritTypography.mono(13),
                                            decoration: const InputDecoration(
                                              labelText: 'Student ID',
                                              hintText: '22K91A0543',
                                            ),
                                            validator: (v) {
                                              if (v == null || v.trim().length < 6) return 'Valid ID required';
                                              if (!RegExp(r'^[A-Za-z0-9]+$').hasMatch(v.trim())) return 'Alphanumeric only';
                                              return null;
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: DropdownButtonFormField<String>(
                                            value: _regDept,
                                            decoration: const InputDecoration(labelText: 'Department'),
                                            items: _departments
                                                .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                                                .toList(),
                                            onChanged: (v) => setState(() => _regDept = v ?? 'CSE'),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    DropdownButtonFormField<String>(
                                      value: _regYear,
                                      decoration: const InputDecoration(labelText: 'Year & Semester'),
                                      items: _years.map((y) => DropdownMenuItem(value: y, child: Text(y))).toList(),
                                      onChanged: (v) => setState(() => _regYear = v ?? _years.first),
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _regEmailCtrl,
                                      keyboardType: TextInputType.emailAddress,
                                      decoration: const InputDecoration(
                                        labelText: 'College or Personal Email',
                                        hintText: 'student@kprit.ac.in or name@gmail.com',
                                        prefixIcon: Icon(Icons.email_outlined),
                                      ),
                                      validator: (v) {
                                        if (v == null || !v.contains('@') || !v.contains('.')) {
                                          return 'Enter a valid email address';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _regPassCtrl,
                                      obscureText: _obscureReg,
                                      onChanged: (_) => setState(() {}),
                                      decoration: InputDecoration(
                                        labelText: 'Create Password (min 8 chars)',
                                        prefixIcon: const Icon(Icons.lock_outline),
                                        suffixIcon: IconButton(
                                          icon: Icon(_obscureReg ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                                          onPressed: () => setState(() => _obscureReg = !_obscureReg),
                                        ),
                                      ),
                                      validator: (v) =>
                                          (v == null || v.length < 8) ? 'Password must be at least 8 characters' : null,
                                    ),
                                    if (_regPassCtrl.text.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(999),
                                        child: LinearProgressIndicator(
                                          value: strength,
                                          minHeight: 5,
                                          backgroundColor: KpritColors.surfaceContainer,
                                          color: strength >= 0.75
                                              ? KpritColors.success
                                              : (strength >= 0.45 ? KpritColors.warning : KpritColors.error),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 16),
                                    KpritPressable(
                                      onTap: auth.isLoading ? null : _handleRegister,
                                      child: ElevatedButton(
                                        onPressed: auth.isLoading ? null : _handleRegister,
                                        style: ElevatedButton.styleFrom(backgroundColor: KpritColors.campusOrange),
                                        child: auth.isLoading
                                            ? const SizedBox(
                                                height: 20,
                                                width: 20,
                                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                              )
                                            : const Text('Create Student Account'),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Student IDs are verified against the authorized KPRIT roster. Faculty & Admins are provisioned by Campus Administration.',
                    textAlign: TextAlign.center,
                    style: KpritTypography.body(11, color: KpritColors.onSurfaceVariant),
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
