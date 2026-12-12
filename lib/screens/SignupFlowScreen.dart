import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/BankingService.dart';
import '../services/ApiService.dart';
import '../services/PushNotificationService.dart';
import '../services/SecurityService.dart';
import '../widgets/TranzfaUi.dart';
import 'DashboardScreen.dart';
import 'SupportCenterScreen.dart';

class SignupFlowScreen extends StatefulWidget {
  const SignupFlowScreen({super.key});

  @override
  State<SignupFlowScreen> createState() => _SignupFlowScreenState();
}

class _SignupFlowScreenState extends State<SignupFlowScreen> {
  int _currentStep = 1; // Phone verification, then account details.

  // STEP 1 State: Mobile Number
  String _phoneNumber = "";
  String _countryCode = "+234";
  String _countryFlag = "🇳🇬";

  // STEP 2 State: Personal Details
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _bvnController = TextEditingController();
  bool _marketingOptIn = false;
  bool _pushOptIn = false;
  String? _verificationToken;
  bool _isBvnObscured = true;

  // Account Creation State
  bool _isCapturing = false;
  final AuthRateLimiter _otpRateLimiter = AuthRateLimiter(maxAttempts: 5);

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _dobController.dispose();
    _bvnController.dispose();
    super.dispose();
  }

  Future<void> _nextStep() async {
    if (_currentStep == 1) {
      await _verifyPhoneNumber();
    } else {
      await _completeSignup();
    }
  }

  String get _e164Phone {
    final nationalNumber = _phoneNumber.startsWith('0')
        ? _phoneNumber.substring(1)
        : _phoneNumber;
    return '$_countryCode$nationalNumber';
  }

  Future<void> _verifyPhoneNumber() async {
    if (_phoneNumber.length != 10 && _phoneNumber.length != 11) {
      _showMessage('Enter a valid 10 or 11 digit Nigerian mobile number.');
      return;
    }
    setState(() => _isCapturing = true);
    final sent = await ApiService.initiatePhoneRegistration(_e164Phone);
    if (!mounted) return;
    setState(() => _isCapturing = false);
    if (sent['success'] != true) {
      _showMessage(sent['message']?.toString() ?? 'Could not send verification code.');
      return;
    }
    final codeController = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Verify your phone'),
        content: TextField(
          controller: codeController,
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(labelText: '6 digit SMS code'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, codeController.text.trim()),
            child: const Text('Verify'),
          ),
        ],
      ),
    );
    codeController.dispose();
    if (!mounted || code == null) return;
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _showMessage('Enter the 6 digit code sent to your phone.');
      return;
    }
    if (_otpRateLimiter.isLocked) {
      _showMessage(
        'Too many verification attempts. Try again in ${_otpRateLimiter.remainingCooldown().inSeconds}s.',
      );
      return;
    }
    setState(() => _isCapturing = true);
    final result = await ApiService.verifyRegistrationOtp(phone: _e164Phone, otp: code);
    if (!mounted) return;
    setState(() => _isCapturing = false);
    if (result['success'] == true) {
      _otpRateLimiter.recordSuccess();
      setState(() {
        _verificationToken = result['verificationToken']?.toString();
        _currentStep = 2;
      });
    } else {
      _otpRateLimiter.recordFailure();
      _showMessage(result['message']?.toString() ?? 'Phone verification failed.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _previousStep() {
    if (_currentStep > 1) {
      setState(() {
        if (_currentStep == 2) _verificationToken = null;
        _currentStep--;
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _completeSignup() async {
    if (_isCapturing) return;
    setState(() {
      _isCapturing = true;
    });

    final nameParts = _fullNameController.text.trim().split(RegExp(r'\s+'));
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final passErr = SecurityService.passwordPolicyError(password);
    if (nameParts.length < 2 ||
        !SecurityService.isValidEmail(email) ||
        passErr != null ||
        _verificationToken == null) {
      setState(() => _isCapturing = false);
      _showMessage(passErr ?? 'Enter your full name, email, strong password and verify your phone first.');
      return;
    }
    final dob = _parseDateOfBirth(_dobController.text.trim());
    if (_dobController.text.trim().isNotEmpty && dob == null) {
      setState(() => _isCapturing = false);
      _showMessage('Date of birth must be entered as DD/MM/YYYY.');
      return;
    }
    final bvn = _bvnController.text.trim();
    if (bvn.isNotEmpty && !RegExp(r'^\d{11}$').hasMatch(bvn)) {
      setState(() => _isCapturing = false);
      _showMessage('BVN/NIN must contain 11 digits.');
      return;
    }

    final res = await ApiService.createPersonalAccount(
      phone: _e164Phone,
      firstName: nameParts.first,
      lastName: nameParts.skip(1).join(' '),
      email: email,
      password: password,
      verificationToken: _verificationToken!,
      dateOfBirth: dob,
      bvnOrNin: bvn.isEmpty ? null : bvn,
      marketingOptIn: _marketingOptIn,
    );

    if (!mounted) return;

    if (res['success'] == true) {
      final bankService = Provider.of<BankingService>(context, listen: false);
      bankService.login(_fullNameController.text.trim(), email);
      final profile = await ApiService.fetchCurrentProfile();
      if (!mounted) return;
      if (profile != null) bankService.applyServerProfile(profile);
      ApiService.listenForPushTokenRefreshes();
      if (_pushOptIn && await PushNotificationService.requestPermission()) {
        final token = await PushNotificationService.getToken();
        if (token != null) await ApiService.registerPushToken(token);
      }
      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
        (route) => false,
      );
    } else {
      setState(() {
        _isCapturing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: TranzfaTokens.of(context).crimson,
          content: Text(res['message'] ?? 'Registration failed'),
        ),
      );
    }
  }

  String? _parseDateOfBirth(String value) {
    if (value.isEmpty) return null;
    final match = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(value);
    if (match == null) return null;
    final isoDate = '${match[3]}-${match[2]}-${match[1]}';
    return DateTime.tryParse(isoDate) == null ? null : isoDate;
  }

  // Keypad Tap Handler for Step 1
  void _onKeyPress(String key) {
    if (key == 'backspace') {
      if (_phoneNumber.isNotEmpty) {
        setState(() {
          _phoneNumber = _phoneNumber.substring(0, _phoneNumber.length - 1);
        });
      }
    } else {
      if (_phoneNumber.length < 11) {
        setState(() {
          _phoneNumber += key;
        });
      }
    }
  }

  String _formatPhoneNumber(String digits) {
    if (digits.isEmpty) return '080 0000 0000';
    if (digits.length <= 3) return digits;
    if (digits.length <= 7) return '${digits.substring(0, 3)} ${digits.substring(3)}';
    return '${digits.substring(0, 3)} ${digits.substring(3, digits.length > 7 ? 7 : digits.length)} ${digits.substring(7)}';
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
              // TOP NAVIGATION & STEP PROGRESS BAR
              _buildTopStepHeader(),

              // DYNAMIC STEP CONTENT BODY
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  child: _buildCurrentStepView(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Header with Tranzfa guided milestones & Sapphire-Gold progress bar
  Widget _buildTopStepHeader() {
    final t = TranzfaTokens.of(context);
    final double progress = (_currentStep / 2.0).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 16, 10),
      child: Column(
        children: [
          TranzfaBackHeader(
            title: 'Create your account',
            padding: EdgeInsets.zero,
            onBack: _previousStep,
            onCall: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const SupportCenterScreen(),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _stepMilestoneChip(
                t: t,
                number: '1',
                label: 'Phone OTP',
                active: _currentStep == 1,
                done: _currentStep > 1,
              ),
              const SizedBox(width: 8),
              _stepMilestoneChip(
                t: t,
                number: '2',
                label: 'Profile & BVN',
                active: _currentStep == 2,
                done: false,
              ),
              const SizedBox(width: 8),
              _stepMilestoneChip(
                t: t,
                number: '3',
                label: 'NUBAN Ready',
                active: false,
                done: false,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'STEP $_currentStep OF 2',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textAccent,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _currentStep == 1
                      ? 'Verify mobile number'
                      : 'Identity & security setup',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TranzfaProgressBar(value: progress, height: 6),
        ],
      ),
    );
  }

  Widget _stepMilestoneChip({
    required TranzfaTokens t,
    required String number,
    required String label,
    required bool active,
    required bool done,
  }) {
    final highlighted = active || done;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: highlighted
              ? t.textAccent.withValues(alpha: 0.1)
              : t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: highlighted
                ? t.sapphireLink.withValues(alpha: 0.65)
                : t.border,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done
                    ? t.jade
                    : (active ? t.textAccent : t.border),
              ),
              alignment: Alignment.center,
              child: done
                  ? const Icon(Icons.check, size: 11, color: Colors.white)
                  : Text(
                      number,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white : t.textMuted,
                      ),
                    ),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10.5,
                  fontWeight: highlighted ? FontWeight.w600 : FontWeight.w500,
                  color: highlighted ? t.textPrimary : t.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentStepView() {
    switch (_currentStep) {
      case 1:
        return _buildStep1MobileNumber();
      case 2:
        return _buildStep2PersonalDetails();
      default:
        return _buildStep1MobileNumber();
    }
  }

  // ==========================================
  // STEP 1: Enter Mobile Number + Custom Keypad
  // ==========================================
  Widget _buildStep1MobileNumber() {
    final t = TranzfaTokens.of(context);
    return KeyedSubtree(
      key: const ValueKey(1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Let’s get you started.',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.48,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Open a branchless Tranzfa NUBAN account in minutes.',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textMuted,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: t.textAccent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: t.isDark
                            ? Colors.white.withValues(alpha: 0.18)
                            : t.sapphireLink.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 16,
                          color: t.iconColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Zero branch queues • Instant 10-digit NUBAN after OTP & details.',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11.5,
                              color: t.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  TranzfaSurfaceCard(
                    padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
                    radius: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mobile number',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: t.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Text(_countryFlag, style: const TextStyle(fontSize: 18)),
                            const SizedBox(width: 6),
                            Text(
                              _countryCode,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Container(
                              height: 22,
                              width: 1,
                              margin: const EdgeInsets.symmetric(horizontal: 12),
                              color: t.border,
                            ),
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      _formatPhoneNumber(_phoneNumber),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: _phoneNumber.isEmpty
                                            ? t.textMuted.withValues(alpha: 0.65)
                                            : t.textPrimary,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 2,
                                    height: 20,
                                    margin: const EdgeInsets.only(left: 4),
                                    color: t.jade,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'We will send a 6-digit code to verify this number.',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0),
            child: TranzfaPrimaryButton(
              label: 'Continue',
              trailingArrow: true,
              isLoading: _isCapturing,
              onPressed: _phoneNumber.length >= 10 && !_isCapturing
                  ? _nextStep
                  : null,
            ),
          ),

          const SizedBox(height: 14),

          Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
            decoration: t.cardDecoration(radius: 24).copyWith(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                _buildKeypadRow(['1', '2', '3']),
                const SizedBox(height: 10),
                _buildKeypadRow(['4', '5', '6']),
                const SizedBox(height: 10),
                _buildKeypadRow(['7', '8', '9']),
                const SizedBox(height: 10),
                _buildKeypadRow(['', '0', 'backspace']),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeypadRow(List<String> keys) {
    final t = TranzfaTokens.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: keys.map((key) {
        if (key.isEmpty) {
          return const SizedBox(width: 76, height: 44);
        }
        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _onKeyPress(key),
          child: Container(
            width: 76,
            height: 44,
            alignment: Alignment.center,
            child: key == 'backspace'
                ? Icon(Icons.backspace_outlined, color: t.textMuted, size: 20)
                : Text(
                    key,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        );
      }).toList(),
    );
  }

  // ==========================================
  // STEP 2: Tell us a bit about yourself
  // ==========================================
  Widget _buildStep2PersonalDetails() {
    final t = TranzfaTokens.of(context);
    return KeyedSubtree(
      key: const ValueKey(2),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tell us about yourself',
              style: TextStyle(
                fontFamily: 'Inter',
                color: t.textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.48,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Provide your legal details as they appear on BVN or NIN.',
              style: TextStyle(
                fontFamily: 'Inter',
                color: t.textMuted,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.textAccent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: t.isDark
                      ? Colors.white.withValues(alpha: 0.18)
                      : t.sapphireLink.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.account_balance_outlined, size: 18, color: t.iconColor),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Dial *565*0# on your registered SIM anytime to retrieve your 11-digit BVN for higher Tier limits.',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textPrimary,
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildInputField(
              label: 'Full legal name',
              controller: _fullNameController,
              hintText: 'e.g. Adaobi Okafor',
              icon: Icons.person_outline_rounded,
            ),
            const SizedBox(height: 12),
            _buildInputField(
              label: 'Email address',
              controller: _emailController,
              hintText: 'name@example.com',
              icon: Icons.email_outlined,
            ),
            const SizedBox(height: 12),
            _buildInputField(
              label: 'Create password',
              controller: _passwordController,
              hintText: 'At least 8 characters',
              obscureText: true,
              icon: Icons.lock_outline,
            ),
            const SizedBox(height: 6),
            Text(
              'Use at least 8 characters. Keep your password private.',
              style: TextStyle(fontFamily: 'Inter', color: t.textMuted, fontSize: 11.5),
            ),
            const SizedBox(height: 12),
            _buildInputField(
              label: 'Date of birth',
              controller: _dobController,
              hintText: 'DD/MM/YYYY (optional)',
              icon: Icons.calendar_today_outlined,
            ),
            const SizedBox(height: 12),
            _buildInputField(
              label: 'BVN or NIN (Optional)',
              controller: _bvnController,
              hintText: '11-digit verification number',
              obscureText: _isBvnObscured,
              suffixIcon: IconButton(
                icon: TranzfaSvgIcon(
                  'eye',
                  size: 18,
                  color: _isBvnObscured ? t.textMuted : t.textAccent,
                ),
                onPressed: () {
                  setState(() => _isBvnObscured = !_isBvnObscured);
                },
              ),
            ),
            const SizedBox(height: 16),
            TranzfaSurfaceCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  CheckboxListTile(
                    value: _marketingOptIn,
                    onChanged: (value) => setState(() => _marketingOptIn = value ?? false),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      'Send me product updates and offers by email. Optional.',
                      style: TextStyle(fontFamily: 'Inter', color: t.textPrimary, fontSize: 12),
                    ),
                    activeColor: t.jade,
                  ),
                  Divider(height: 1, color: t.border),
                  CheckboxListTile(
                    value: _pushOptIn,
                    onChanged: (value) => setState(() => _pushOptIn = value ?? false),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      'Enable account and security push alerts on this device.',
                      style: TextStyle(fontFamily: 'Inter', color: t.textPrimary, fontSize: 12),
                    ),
                    activeColor: t.jade,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            TranzfaPrimaryButton(
              label: _isCapturing ? 'Creating account…' : 'Create account',
              isLoading: _isCapturing,
              trailingArrow: true,
              onPressed: _isCapturing ? null : _completeSignup,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TranzfaSvgIcon('lock', size: 13, color: t.textMuted),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'By continuing, you agree to Tranzfa Terms and Privacy Policy.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Inter', color: t.textMuted, fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    required String hintText,
    IconData? icon,
    bool obscureText = false,
    Widget? suffixIcon,
  }) {
    final t = TranzfaTokens.of(context);
    return TranzfaSurfaceCard(
      padding: const EdgeInsets.fromLTRB(15, 11, 15, 9),
      radius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontFamily: 'Inter', color: t.textMuted, fontSize: 11, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: controller,
            obscureText: obscureText,
            style: TextStyle(fontFamily: 'Inter', color: t.textPrimary, fontSize: 14.5, fontWeight: FontWeight.w500),
            decoration: InputDecoration(
              filled: false,
              isDense: true,
              hintText: hintText,
              hintStyle: TextStyle(fontFamily: 'Inter', color: t.textMuted.withValues(alpha: 0.7), fontSize: 14.5),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 4),
              suffixIcon: suffixIcon ?? (icon != null ? Icon(icon, color: t.textMuted, size: 18) : null),
            ),
          ),
        ],
      ),
    );
  }
}
