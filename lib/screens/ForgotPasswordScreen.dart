import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/ApiService.dart';
import '../services/BankingService.dart';
import '../services/SecurityService.dart';
import '../theme/AppTheme.dart';
import '../widgets/TranzfaUi.dart';

/// Unique multi-step Tranzfa Vault password recovery flow (`Identify -> Verify -> Reset`)
/// with selectable recovery channels, segmented 6-digit OTP vault, and live password strength meter.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  static const String _demoCode = '482910';

  final TextEditingController _identifierController = TextEditingController();
  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  int _step = 0; // 0: Identify, 1: Verify, 2: Reset, 3: Complete
  String _channel = 'sms'; // sms, email, key
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _isSubmitting = false;
  String? _verificationToken;
  int _resendSeconds = 45;
  Timer? _resendTimer;
  final AuthRateLimiter _otpRateLimiter = AuthRateLimiter(maxAttempts: 5);

  bool get _canUseDebugOtp =>
      kDebugMode && ApiService.authBaseUrl.trim().isEmpty;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _identifierController.dispose();
    for (final c in _otpControllers) {
      c.dispose();
    }
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 45);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  String _maskedIdentifier() {
    final raw = _identifierController.text.trim();
    if (raw.isEmpty) return '+234 •••• 0000';
    if (raw.contains('@')) {
      final parts = raw.split('@');
      final name = parts.first;
      final prefix = name.length <= 2 ? name : '${name.substring(0, 2)}••••';
      return '$prefix@${parts.last}';
    }
    if (raw.length >= 4) {
      return '••••••${raw.substring(raw.length - 4)}';
    }
    return raw;
  }

  int get _passwordStrengthScore {
    final p = _newPasswordController.text;
    int score = 0;
    if (p.length >= 8) score++;
    if (RegExp(r'[A-Z]').hasMatch(p) && RegExp(r'[a-z]').hasMatch(p)) score++;
    if (RegExp(r'\d').hasMatch(p)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) score++;
    return score;
  }

  String get _strengthLabel {
    switch (_passwordStrengthScore) {
      case 0:
      case 1:
        return 'Weak';
      case 2:
        return 'Fair';
      case 3:
        return 'Strong';
      default:
        return 'Bank-Grade Vault';
    }
  }

  Future<void> _advanceFromIdentify() async {
    final identifier = _identifierController.text.trim();
    if (identifier.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter your registered email or Nigerian phone number.'),
        ),
      );
      return;
    }
    if (_canUseDebugOtp || !ApiService.hasAuthBackend) {
      setState(() => _step = 1);
      _startResendCountdown();
      return;
    }

    setState(() => _isSubmitting = true);
    final res = await ApiService.forgotPassword(
      identifier: identifier,
      channel: _channel == 'email' ? 'EMAIL' : 'SMS',
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (res['success'] == true) {
      setState(() => _step = 1);
      _startResendCountdown();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ?? 'Could not dispatch recovery code.',
          ),
        ),
      );
    }
  }

  Future<void> _resendCode() async {
    if (_resendSeconds > 0 || _isSubmitting) return;
    _startResendCountdown();
    if (_canUseDebugOtp || !ApiService.hasAuthBackend) return;
    await ApiService.forgotPassword(
      identifier: _identifierController.text.trim(),
      channel: _channel == 'email' ? 'EMAIL' : 'SMS',
    );
  }

  void _fillDemoOtp() {
    if (!_canUseDebugOtp) return;
    for (int i = 0; i < 6; i++) {
      _otpControllers[i].text = _demoCode[i];
    }
    setState(() {});
  }

  Future<void> _advanceFromVerify() async {
    if (_otpRateLimiter.isLocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Too many failed code attempts. Wait ${_otpRateLimiter.remainingCooldown().inSeconds}s.',
          ),
        ),
      );
      return;
    }
    final code = _otpControllers.map((c) => c.text.trim()).join();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _otpRateLimiter.recordFailure();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter the 6-digit recovery code sent to you.'),
        ),
      );
      return;
    }
    if (_canUseDebugOtp || !ApiService.hasAuthBackend) {
      if (_canUseDebugOtp && !SecurityService.constantTimeEquals(code, _demoCode)) {
        _otpRateLimiter.recordFailure();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Verification code did not match.'),
          ),
        );
        return;
      }
      _otpRateLimiter.recordSuccess();
      _resendTimer?.cancel();
      setState(() => _step = 2);
      return;
    }

    setState(() => _isSubmitting = true);
    final res = await ApiService.verifyPasswordResetOtp(
      identifier: _identifierController.text.trim(),
      otp: code,
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (res['success'] == true &&
        (res['verificationToken']?.toString().isNotEmpty ?? false)) {
      _otpRateLimiter.recordSuccess();
      _resendTimer?.cancel();
      setState(() {
        _verificationToken = res['verificationToken']?.toString();
        _step = 2;
      });
    } else {
      _otpRateLimiter.recordFailure();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ?? 'Verification code did not match.',
          ),
        ),
      );
    }
  }

  Future<void> _submitNewPassword() async {
    final nextPass = _newPasswordController.text.trim();
    final confirmPass = _confirmPasswordController.text.trim();
    final policyErr = SecurityService.passwordPolicyError(nextPass);
    if (policyErr != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(policyErr)),
      );
      return;
    }
    if (!SecurityService.constantTimeEquals(nextPass, confirmPass)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Passwords do not match.')),
      );
      return;
    }

    if (_canUseDebugOtp || !ApiService.hasAuthBackend) {
      final bankErr = Provider.of<BankingService>(context, listen: false)
          .updateDemoPassword(nextPass);
      if (bankErr != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(bankErr)));
        return;
      }
      setState(() => _step = 3);
      return;
    }

    setState(() => _isSubmitting = true);
    final res = await ApiService.resetPassword(
      identifier: _identifierController.text.trim(),
      verificationToken: _verificationToken ?? '',
      newPassword: nextPass,
      confirmPassword: confirmPass,
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (res['success'] == true) {
      setState(() => _step = 3);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message']?.toString() ?? 'Password reset failed.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              TranzfaBackHeader(
                title: 'Password Recovery',
                onBack: () {
                  if (_step > 0 && _step < 3) {
                    setState(() => _step--);
                  } else {
                    Navigator.of(context).maybePop();
                  }
                },
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildVaultHeaderCard(t),
                      const SizedBox(height: 18),
                      if (_step == 0) _buildIdentifyStep(t),
                      if (_step == 1) _buildVerifyStep(t),
                      if (_step == 2) _buildResetStep(t),
                      if (_step == 3) _buildCompletedStep(t),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVaultHeaderCard(TranzfaTokens t) {
    final activeIndex = _step.clamp(0, 2);
    const labels = ['Identify', 'Verify', 'Reset'];

    return TranzfaGradientCard(
      radius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: AppTheme.brandButtonGradient,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Iconsax.shield_security,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TRANZFA SECURITY VAULT',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _step == 3
                          ? 'Credentials Restored'
                          : 'Step ${activeIndex + 1} of 3 • ${labels[activeIndex]}',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: List.generate(3, (i) {
              final reached = _step == 3 || i <= activeIndex;
              return Expanded(
                child: Container(
                  height: 6,
                  margin: EdgeInsets.only(right: i < 2 ? 8 : 0),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    gradient: reached ? AppTheme.brandButtonGradient : null,
                    color: reached
                        ? null
                        : Colors.white.withValues(alpha: 0.16),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          Row(
            children: List.generate(3, (i) {
              final active = _step == 3 || i <= activeIndex;
              return Expanded(
                child: Text(
                  labels[i],
                  textAlign: i == 0
                      ? TextAlign.left
                      : (i == 2 ? TextAlign.right : TextAlign.center),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: active
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.52),
                    fontSize: 11,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildIdentifyStep(TranzfaTokens t) {
    return TranzfaSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Locate your Tranzfa account',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Pick how you want to receive a one-time recovery token.',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textMuted,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _channelCard(
                  t,
                  id: 'sms',
                  icon: Iconsax.message_text,
                  title: 'SMS OTP',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _channelCard(
                  t,
                  id: 'email',
                  icon: Iconsax.sms,
                  title: 'Email',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _channelCard(
                  t,
                  id: 'key',
                  icon: Iconsax.key,
                  title: 'Passkey',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _identifierController,
            decoration: const InputDecoration(
              labelText: 'Registered Phone or Email',
              hintText: 'demo@tranzfa.test or +234...',
            ),
          ),
          const SizedBox(height: 16),
          TranzfaPrimaryButton(
            label: 'Send Verification Code',
            trailingArrow: true,
            isLoading: _isSubmitting,
            onPressed: _advanceFromIdentify,
          ),
        ],
      ),
    );
  }

  Widget _channelCard(
    TranzfaTokens t, {
    required String id,
    required IconData icon,
    required String title,
  }) {
    final selected = _channel == id;
    return GestureDetector(
      onTap: () => setState(() => _channel = id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          gradient: selected ? AppTheme.brandButtonGradient : null,
          color: selected ? null : t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? Colors.white.withValues(alpha: 0.28)
                : t.border,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? Colors.white : t.iconColor,
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                color: selected ? Colors.white : t.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVerifyStep(TranzfaTokens t) {
    return TranzfaSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Enter 6-digit recovery vault code',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textPrimary,
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Code sent via ${_channel.toUpperCase()} to ${_maskedIdentifier()}.',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textMuted,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: List.generate(6, (i) {
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < 5 ? 6 : 0),
                  child: TextField(
                    controller: _otpControllers[i],
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 1,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      filled: true,
                      fillColor: t.surface,
                    ),
                    onChanged: (val) {
                      if (val.isNotEmpty && i < 5) {
                        FocusScope.of(context).nextFocus();
                      }
                    },
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (_canUseDebugOtp)
                Flexible(
                  child: GestureDetector(
                    onTap: _fillDemoOtp,
                    child: Text(
                      'Auto-fill Demo Code',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.sapphireLink,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _resendSeconds == 0 ? _resendCode : null,
                child: Text(
                  _resendSeconds > 0
                      ? 'Resend in ${_resendSeconds}s'
                      : 'Resend code',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: _resendSeconds > 0 ? t.textMuted : t.sapphireLink,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          TranzfaPrimaryButton(
            label: 'Verify Code',
            trailingArrow: true,
            isLoading: _isSubmitting,
            onPressed: _advanceFromVerify,
          ),
        ],
      ),
    );
  }

  Widget _buildResetStep(TranzfaTokens t) {
    final score = _passwordStrengthScore;

    return TranzfaSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Set your new password',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textPrimary,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Protect your Naira account with a strong password.',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textMuted,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _newPasswordController,
            obscureText: _obscureNew,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'New Password',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureNew ? Iconsax.eye : Iconsax.eye_slash,
                  size: 18,
                  color: t.textMuted,
                ),
                onPressed: () => setState(() => _obscureNew = !_obscureNew),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: List.generate(4, (i) {
              final active = i < score;
              return Expanded(
                child: Container(
                  height: 5,
                  margin: EdgeInsets.only(right: i < 3 ? 6 : 0),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    gradient: active ? AppTheme.brandButtonGradient : null,
                    color: active ? null : t.progressTrack,
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 6),
          Text(
            'Strength: $_strengthLabel',
            style: TextStyle(
              fontFamily: 'Inter',
              color: score >= 3 ? t.jade : t.textMuted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _confirmPasswordController,
            obscureText: _obscureConfirm,
            decoration: InputDecoration(
              labelText: 'Confirm New Password',
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirm ? Iconsax.eye : Iconsax.eye_slash,
                  size: 18,
                  color: t.textMuted,
                ),
                onPressed: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
              ),
            ),
          ),
          const SizedBox(height: 18),
          TranzfaPrimaryButton(
            label: 'Update Password',
            trailingArrow: true,
            onPressed: _submitNewPassword,
          ),
        ],
      ),
    );
  }

  Widget _buildCompletedStep(TranzfaTokens t) {
    return TranzfaSurfaceCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: t.iconBadgeDecoration(radius: 18, active: true),
            alignment: Alignment.center,
            child: const Icon(
              Iconsax.shield_tick,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Password Updated',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textPrimary,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Your Tranzfa password has been secured. You can now sign in with your new credentials.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textMuted,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          TranzfaPrimaryButton(
            label: 'Return to Log In',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
