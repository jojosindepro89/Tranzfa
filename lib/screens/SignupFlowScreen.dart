import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../services/BankingService.dart';
import '../services/ApiService.dart';
import '../services/BiometricService.dart';
import '../services/PushNotificationService.dart';
import '../services/SecurityService.dart';
import '../widgets/TranzfaKycDocumentPicker.dart';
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
  final TextEditingController _phoneController = TextEditingController();
  final String _countryCode = "+234";
  final String _countryFlag = "🇳🇬";
  String _verificationChannel = "SMS";

  // STEP 2 State: Personal Details
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _bvnController = TextEditingController();
  final TextEditingController _docNumberController = TextEditingController();
  DateTime? _selectedDob;
  String _selectedDocType = 'NONE';
  TranzfaPickedKycDoc? _frontDoc;
  TranzfaPickedKycDoc? _backDoc;
  bool _marketingOptIn = false;
  bool _pushOptIn = false;
  String? _verificationToken;
  bool _isBvnObscured = true;

  // Account Creation State
  bool _isCapturing = false;
  final AuthRateLimiter _otpRateLimiter = AuthRateLimiter(maxAttempts: 5);

  @override
  void dispose() {
    _phoneController.dispose();
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _dobController.dispose();
    _bvnController.dispose();
    _docNumberController.dispose();
    super.dispose();
  }

  Future<void> _nextStep() async {
    if (_currentStep == 1) {
      await _verifyPhoneNumber();
    } else {
      await _completeSignup();
    }
  }

  String get _normalizedPhoneDigits =>
      _phoneController.text.replaceAll(RegExp(r'\D'), '');

  String get _e164Phone {
    final digits = _normalizedPhoneDigits;
    final nationalNumber = digits.startsWith('0')
        ? digits.substring(1)
        : digits;
    return '$_countryCode$nationalNumber';
  }

  Future<void> _verifyPhoneNumber() async {
    final digits = _normalizedPhoneDigits;
    if (digits.length != 10 && digits.length != 11) {
      _showMessage('Enter a valid 10 or 11 digit Nigerian mobile number.');
      return;
    }
    setState(() => _isCapturing = true);
    final sent = await ApiService.initiatePhoneRegistration(
      _e164Phone,
      channel: _verificationChannel,
    );
    if (!mounted) return;
    setState(() => _isCapturing = false);
    if (sent['success'] != true) {
      _showMessage(sent['message']?.toString() ?? 'Could not send verification code.');
      return;
    }
    final channelLabel = switch (_verificationChannel) {
      'WHATSAPP' => 'WhatsApp',
      'VOICE' => 'Voice Call',
      _ => 'SMS',
    };
    final code = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => TranzfaTextControllerScope(
        builder: (_, codeController) => AlertDialog(
          title: const Text('Verify your phone'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Enter the 6-digit code sent via $channelLabel to $_e164Phone.',
                style: const TextStyle(fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('signupOtpDialogField'),
                controller: codeController,
                autofocus: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                onSubmitted: (val) => Navigator.pop(dialogContext, val.trim()),
                decoration: InputDecoration(
                  labelText: '6 digit $channelLabel code',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                final resend = await ApiService.resendOtp(
                  identifier: _e164Phone,
                  purpose: 'REGISTRATION',
                  channel: _verificationChannel,
                );
                if (!mounted) return;
                _showMessage(
                  resend['message']?.toString() ??
                      'Verification code resent via $channelLabel.',
                );
              },
              child: const Text('Resend'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, codeController.text.trim()),
              child: const Text('Verify'),
            ),
          ],
        ),
      ),
    );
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
    if (result['success'] == true) {
      _otpRateLimiter.recordSuccess();
      setState(() {
        _isCapturing = false;
        _verificationToken = result['verificationToken']?.toString();
        _currentStep = 2;
      });
    } else {
      setState(() => _isCapturing = false);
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
      _showMessage('Select a valid date of birth from the calendar.');
      return;
    }
    final bvn = _bvnController.text.trim();
    if (!RegExp(r'^\d{11}$').hasMatch(bvn)) {
      setState(() => _isCapturing = false);
      _showMessage('Your 11-digit BVN is required to create a Nigerian digital bank account.');
      return;
    }
    final docNumber = _docNumberController.text.trim();
    if (_selectedDocType != 'NONE') {
      if (docNumber.length < 5) {
        setState(() => _isCapturing = false);
        _showMessage('Enter your ID document number or choose "Add Later".');
        return;
      }
      if (_frontDoc == null) {
        setState(() => _isCapturing = false);
        _showMessage('Upload the front copy of your selected ID document.');
        return;
      }
    }

    final res = await ApiService.createPersonalAccount(
      phone: _e164Phone,
      firstName: nameParts.first,
      lastName: nameParts.skip(1).join(' '),
      email: email,
      password: password,
      verificationToken: _verificationToken!,
      dateOfBirth: dob,
      bvnOrNin: bvn,
      documentType: _selectedDocType == 'NONE' ? null : _selectedDocType,
      documentNumber: _selectedDocType == 'NONE' ? null : docNumber,
      documentUrl: _selectedDocType == 'NONE' ? null : _frontDoc?.dataUri,
      documentBackUrl: _selectedDocType == 'NONE' ? null : _backDoc?.dataUri,
      marketingOptIn: _marketingOptIn,
    );

    if (!mounted) return;

    if (res['success'] == true) {
      final bankService = Provider.of<BankingService>(context, listen: false);
      final fullName = _fullNameController.text.trim();
      bankService.login(fullName, email);
      final profile = await ApiService.fetchCurrentProfile();
      if (!mounted) return;
      if (profile != null) bankService.applyServerProfile(profile);
      final canBio = await BiometricService.canAuthenticate();
      await bankService.rememberAuthenticatedAccount(
        identifier: email,
        fullName: fullName,
        password: password,
        biometricsEnabled: canBio || bankService.biometricsEnabled,
        isPinSet: (profile?['isPinSet'] ?? profile?['pinSet']) == true,
      );
      if (canBio && ApiService.hasLiveSession) {
        await ApiService.registerDevicePasskey();
      }
      TextInput.finishAutofillContext();
      if (!mounted) return;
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
    final isoMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
    if (isoMatch != null) {
      return DateTime.tryParse(value) == null ? null : value;
    }
    final match = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(value);
    if (match == null) return null;
    final isoDate = '${match[3]}-${match[2]}-${match[1]}';
    return DateTime.tryParse(isoDate) == null ? null : isoDate;
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final latestEligible = DateTime(now.year - 16, now.month, now.day);
    final initialDate = _selectedDob ?? DateTime(now.year - 25, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate.isAfter(latestEligible) ? latestEligible : initialDate,
      firstDate: DateTime(1920, 1, 1),
      lastDate: latestEligible,
      helpText: 'Select date of birth',
    );
    if (picked != null && mounted) {
      final iso =
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      setState(() {
        _selectedDob = picked;
        _dobController.text = iso;
      });
    }
  }

  Future<void> _pickSignupKycDocument({required bool isFront}) async {
    final doc = await TranzfaKycDocumentPicker.showPickerSheet(
      context,
      title: isFront ? 'Upload ID front copy' : 'Upload ID back copy',
    );
    if (doc == null || !mounted) return;
    setState(() {
      if (isFront) {
        _frontDoc = doc;
      } else {
        _backDoc = doc;
      }
    });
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
                              child: TextField(
                                key: const Key('signupPhoneField'),
                                controller: _phoneController,
                                keyboardType: TextInputType.phone,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.telephoneNumberNational],
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(11),
                                ],
                                onChanged: (_) => setState(() {}),
                                onSubmitted: (_) {
                                  if (_normalizedPhoneDigits.length >= 10 &&
                                      !_isCapturing) {
                                    _nextStep();
                                  }
                                },
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textPrimary,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.5,
                                ),
                                decoration: InputDecoration(
                                  filled: false,
                                  isDense: true,
                                  hintText: '080 0000 0000',
                                  hintStyle: TextStyle(
                                    fontFamily: 'Inter',
                                    color: t.textMuted.withValues(alpha: 0.65),
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.5,
                                  ),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _verificationChannelChip(
                          t: t,
                          key: const Key('signupChannelSmsBtn'),
                          icon: Icons.sms_outlined,
                          label: 'SMS',
                          selected: _verificationChannel == 'SMS',
                          onTap: () =>
                              setState(() => _verificationChannel = 'SMS'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _verificationChannelChip(
                          t: t,
                          key: const Key('signupChannelWhatsappBtn'),
                          icon: Icons.chat_bubble_outline,
                          label: 'WhatsApp',
                          selected: _verificationChannel == 'WHATSAPP',
                          onTap: () =>
                              setState(() => _verificationChannel = 'WHATSAPP'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _verificationChannelChip(
                          t: t,
                          key: const Key('signupChannelVoiceBtn'),
                          icon: Icons.phone_in_talk_outlined,
                          label: 'Voice',
                          selected: _verificationChannel == 'VOICE',
                          onTap: () =>
                              setState(() => _verificationChannel = 'VOICE'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    switch (_verificationChannel) {
                      'WHATSAPP' =>
                        'We will send a 6-digit verification code to your WhatsApp.',
                      'VOICE' =>
                        'We will call your phone and speak your 6-digit verification code.',
                      _ =>
                        'We will send a 6-digit code via SMS to verify this number.',
                    },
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
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: TranzfaPrimaryButton(
              label: 'Continue',
              trailingArrow: true,
              isLoading: _isCapturing,
              onPressed: _normalizedPhoneDigits.length >= 10 && !_isCapturing
                  ? _nextStep
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _verificationChannelChip({
    required TranzfaTokens t,
    required Key key,
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? t.jade.withValues(alpha: 0.12)
              : t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? t.jade : t.border,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? t.jade : t.textMuted,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? t.textPrimary : t.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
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
                      'Dial *565*0# on your registered SIM anytime to retrieve your compulsory 11-digit BVN (required by CBN for Nigerian digital bank accounts).',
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
              fieldKey: const Key('signupDobField'),
              controller: _dobController,
              hintText: 'Tap to select date (YYYY-MM-DD)',
              icon: Icons.calendar_today_outlined,
              readOnly: true,
              onTap: _pickDateOfBirth,
            ),
            const SizedBox(height: 12),
            _buildInputField(
              label: 'Bank Verification Number (BVN) *',
              fieldKey: const Key('signupBvnField'),
              controller: _bvnController,
              hintText: 'Compulsory 11-digit BVN',
              obscureText: _isBvnObscured,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(11),
              ],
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
            const SizedBox(height: 12),
            _buildKycDocumentUploadCard(t),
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

  Widget _buildKycDocumentUploadCard(TranzfaTokens t) {
    const docTypes = <Map<String, String>>[
      {'code': 'NONE', 'label': 'Add Later'},
      {'code': 'NATIONAL_ID', 'label': 'NIN Slip / Card'},
      {'code': 'DRIVERS_LICENSE', 'label': "Driver's License"},
      {'code': 'PASSPORT', 'label': 'Intl. Passport'},
      {'code': 'VOTERS_CARD', 'label': "Voter's Card"},
    ];
    return TranzfaSurfaceCard(
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
      radius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.badge_outlined, size: 16, color: t.jade),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Nigerian KYC ID Document (CBS Ready)',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Upload now or from Account Upgrades so full verification is ready when CBS goes live.',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textMuted,
              fontSize: 11,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: docTypes.map((doc) {
              final code = doc['code']!;
              final selected = _selectedDocType == code;
              return ChoiceChip(
                key: Key('signupDocChip_$code'),
                label: Text(doc['label']!),
                selected: selected,
                onSelected: (val) {
                  if (val) setState(() => _selectedDocType = code);
                },
                selectedColor: t.jade.withValues(alpha: 0.16),
                backgroundColor: t.surface,
                labelStyle: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? t.textPrimary : t.textMuted,
                ),
                side: BorderSide(color: selected ? t.jade : t.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              );
            }).toList(),
          ),
          if (_selectedDocType != 'NONE') ...[
            const SizedBox(height: 12),
            TextField(
              key: const Key('signupDocNumberField'),
              controller: _docNumberController,
              style: TextStyle(
                fontFamily: 'Inter',
                color: t.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                filled: true,
                fillColor: t.surface,
                isDense: true,
                hintText: 'Enter ID / Passport / License number',
                hintStyle: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textMuted.withValues(alpha: 0.7),
                  fontSize: 13.5,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: t.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: t.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: t.jade),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('signupDocFrontBtn'),
                    onPressed: () => _pickSignupKycDocument(isFront: true),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: _frontDoc != null ? t.jade : t.border,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: Icon(
                      _frontDoc != null
                          ? Icons.check_circle_outline
                          : Icons.upload_file_outlined,
                      size: 16,
                      color: _frontDoc != null ? t.jade : t.textPrimary,
                    ),
                    label: Text(
                      _frontDoc != null ? _frontDoc!.name : 'Upload Front *',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: _frontDoc != null ? t.jade : t.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('signupDocBackBtn'),
                    onPressed: () => _pickSignupKycDocument(isFront: false),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: _backDoc != null ? t.jade : t.border,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: Icon(
                      _backDoc != null
                          ? Icons.check_circle_outline
                          : Icons.upload_file_outlined,
                      size: 16,
                      color: _backDoc != null ? t.jade : t.textPrimary,
                    ),
                    label: Text(
                      _backDoc != null ? _backDoc!.name : 'Upload Back',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: _backDoc != null ? t.jade : t.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInputField({
    required String label,
    Key? fieldKey,
    required TextEditingController controller,
    required String hintText,
    IconData? icon,
    bool obscureText = false,
    bool readOnly = false,
    VoidCallback? onTap,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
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
            key: fieldKey,
            controller: controller,
            obscureText: obscureText,
            readOnly: readOnly,
            onTap: onTap,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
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
