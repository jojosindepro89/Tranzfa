import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../services/BankingService.dart';
import '../services/ApiService.dart';
import '../services/BiometricService.dart';
import '../services/PushNotificationService.dart';
import '../services/SecureVaultService.dart';
import '../widgets/TranzfaUi.dart';
import 'DashboardScreen.dart';
import 'ForgotPasswordScreen.dart';
import 'OnboardingScreen.dart';
import 'SignupFlowScreen.dart';
import 'SupportCenterScreen.dart';

class LoginScreen extends StatefulWidget {
  final bool allowBackToOnboarding;
  final bool autoPromptBiometrics;

  const LoginScreen({
    super.key,
    this.allowBackToOnboarding = false,
    this.autoPromptBiometrics = true,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const String _demoEmail = 'demo@tranzfa.test';
  static const String _demoPhone = '+2348000000000';
  static const String _demoPassword = 'DemoPass123!';

  final TextEditingController _credentialsController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isLoading = false;
  bool _rememberCredentials = true;
  bool _autoBiometricTriggered = false;

  bool get _isLocalDemoMode =>
      kDebugMode && ApiService.authBaseUrl.trim().isEmpty;

  bool _isDemoCredentials(String identifier) {
    final normalized = identifier.trim().toLowerCase();
    return normalized == _demoEmail || identifier.trim() == _demoPhone;
  }

  void _completeDemoLogin() {
    ApiService.clearSession();
    final bankService = Provider.of<BankingService>(context, listen: false);
    bankService.login('Demo User', _demoEmail);
    bankService.applyServerProfile({
      'customerId': 'demo001',
      'firstName': 'Demo',
      'lastName': 'User',
      'fullName': 'Demo User',
      'email': _demoEmail,
      'phone': _demoPhone,
      'kycTier': 'TIER_2',
      'primaryAccountBalance': 250000.0,
      'primaryAccountNumber': '2048591823',
      'primaryBankCode': '090286',
    });
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const DashboardScreen()),
      (_) => false,
    );
  }

  @override
  void initState() {
    super.initState();
    final bankService = Provider.of<BankingService>(context, listen: false);
    final initialIdentifier = bankService.userEmail.isNotEmpty
        ? bankService.userEmail
        : bankService.savedIdentifier;
    if (initialIdentifier.isNotEmpty) {
      _credentialsController.text = initialIdentifier;
      if (SecureVaultService.hasSavedPassword &&
          initialIdentifier.trim().toLowerCase() ==
              SecureVaultService.savedIdentifier.trim().toLowerCase()) {
        _passwordController.text = SecureVaultService.savedPassword;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ApiService.warmUpBackend());
      _maybeAutoPromptBiometrics();
    });
  }

  Future<void> _maybeAutoPromptBiometrics() async {
    if (!mounted || !widget.autoPromptBiometrics || _autoBiometricTriggered) {
      return;
    }
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
      return;
    }
    final bankService = Provider.of<BankingService>(context, listen: false);
    final identifier = _credentialsController.text.trim();
    if (!bankService.hasRegisteredAccount ||
        !bankService.biometricsEnabled ||
        identifier.isEmpty) {
      return;
    }
    final available = await BiometricService.canAuthenticate();
    if (!mounted || !available || _autoBiometricTriggered || _isLoading) {
      return;
    }
    _autoBiometricTriggered = true;
    await _handleBiometricLogin(isAutoTrigger: true);
  }

  @override
  void dispose() {
    _credentialsController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleLogin() async {
    final t = TranzfaTokens.of(context);
    final identifier = _credentialsController.text.trim();
    if (identifier.isEmpty || _passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: t.crimson,
          content: const Text('Enter your email or phone number and password.'),
        ),
      );
      return;
    }

    if (kDebugMode && _isDemoCredentials(identifier)) {
      final bankService = Provider.of<BankingService>(context, listen: false);
      if (bankService.loginRateLimiter.isLocked) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: t.crimson,
            content: Text(
              'Too many attempts. Try again in ${bankService.loginRateLimiter.remainingCooldown().inSeconds}s.',
            ),
          ),
        );
        return;
      }
      if (bankService.verifyDemoPassword(_passwordController.text)) {
        _passwordController.clear();
        _completeDemoLogin();
        return;
      } else if (_isLocalDemoMode) {
        final msg = bankService.loginRateLimiter.isLocked
            ? 'Too many failed attempts. Locked for ${bankService.loginRateLimiter.remainingCooldown().inSeconds}s.'
            : 'Invalid login credentials. Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: t.crimson,
            content: Text(msg),
          ),
        );
        return;
      }
    }

    if (_isLocalDemoMode) {
      final bankService = Provider.of<BankingService>(context, listen: false);
      if (bankService.loginRateLimiter.isLocked) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: t.crimson,
            content: Text(
              'Too many attempts. Try again in ${bankService.loginRateLimiter.remainingCooldown().inSeconds}s.',
            ),
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invalid login credentials. Please try again.'),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final res = await ApiService.loginFactor1(
      email: identifier,
      password: _passwordController.text,
    );

    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });

    if (res['success'] == true) {
      if (res['requireOtp'] == true) {
        _showFactor2OtpModal(
          identifier,
          res['otpRecipientMasked']?.toString() ?? identifier,
          res['message']?.toString() ?? 'A verification code is required for this login.',
        );
      } else {
        _completeLogin(res, identifier, plainPassword: _passwordController.text);
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: t.crimson,
          content: Text(res['message'] ?? 'Authentication failed'),
        ),
      );
    }
  }

  Future<void> _completeLogin(
    Map<String, dynamic> response,
    String identifier, {
    String? plainPassword,
  }) async {
    final token = response['token']?.toString();
    if (token == null || token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The authentication service did not return a valid session.')),
      );
      return;
    }
    final user = response['user'];
    final userMap = user is Map<String, dynamic> ? user : null;
    final email = userMap != null ? userMap['email']?.toString() ?? identifier : identifier;
    final name = userMap != null
        ? userMap['fullName']?.toString() ?? userMap['firstName']?.toString() ?? email
        : email;
    final bankService = Provider.of<BankingService>(context, listen: false);
    bankService.login(name, email);
    if (userMap != null) {
      bankService.applyServerProfile(userMap);
    }

    final bool? resolvedPinSet = (userMap != null &&
            (userMap.containsKey('isPinSet') || userMap.containsKey('pinSet')))
        ? (userMap['isPinSet'] ?? userMap['pinSet']) == true
        : (bankService.isPinSet ? true : null);

    bool canBio = false;
    if (_rememberCredentials) {
      canBio = await BiometricService.canAuthenticate();
      await bankService.rememberAuthenticatedAccount(
        identifier: email.isNotEmpty ? email : identifier,
        fullName:
            bankService.userFullName.isNotEmpty ? bankService.userFullName : name,
        password: plainPassword,
        biometricsEnabled: canBio || bankService.biometricsEnabled,
        isPinSet: resolvedPinSet,
      );
    } else {
      await bankService.forgetSavedAccount();
    }
    TextInput.finishAutofillContext(shouldSave: _rememberCredentials);
    if (!mounted) return;

    ApiService.listenForPushTokenRefreshes();
    unawaited(_syncAfterLogin(
      bankService: bankService,
      rememberCredentials: _rememberCredentials,
      canBio: canBio,
    ));

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const DashboardScreen()),
      (_) => false,
    );
  }

  Future<void> _syncAfterLogin({
    required BankingService bankService,
    required bool rememberCredentials,
    required bool canBio,
  }) async {
    if (!ApiService.hasLiveSession) return;
    final tasks = <Future<void>>[
      bankService.refreshProfileFromServer(),
      bankService.refreshTransactions(),
      bankService.refreshGlobalDashboard(),
      PushNotificationService.getToken().then((pushToken) async {
        if (pushToken != null) {
          await ApiService.registerPushToken(pushToken);
        }
      }),
    ];
    if (rememberCredentials && canBio) {
      tasks.add(ApiService.registerDevicePasskey().then((_) {}));
    }
    await Future.wait(tasks);
  }

  // FACTOR 2: 6-DIGIT OTP VERIFICATION MODAL SHEET
  void _showFactor2OtpModal(String identifier, String recipient, String message) {
    final otpControllers = List.generate(6, (_) => TextEditingController());
    bool isVerifyingOtp = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        final t = TranzfaTokens.of(modalContext);
        return TranzfaModalDisposalScope(
          onDispose: () {
            for (final controller in otpControllers) {
              controller.dispose();
            }
          },
          child: StatefulBuilder(
            builder: (context, setModalState) {
              return Container(
                padding: EdgeInsets.only(
                  top: 20,
                  left: 24,
                  right: 24,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                ),
                decoration: BoxDecoration(
                  color: t.card,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                  border: Border(top: BorderSide(color: t.border, width: 1)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: t.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: t.surface,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Center(
                            child: TranzfaSvgIcon('lock', size: 20, color: t.jade),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Verify verification code',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textPrimary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$message\nSent to $recipient.',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textMuted,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(6, (index) {
                        return SizedBox(
                          width: 46,
                          height: 54,
                          child: TextField(
                            controller: otpControllers[index],
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            maxLength: 1,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: t.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: InputDecoration(
                              counterText: '',
                              filled: true,
                              fillColor: t.surface,
                              contentPadding: EdgeInsets.zero,
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: t.border),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: t.jade, width: 1.5),
                              ),
                            ),
                            onChanged: (val) {
                              if (val.isNotEmpty && index < 5) {
                                FocusScope.of(context).nextFocus();
                              }
                            },
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 24),
                    TranzfaPrimaryButton(
                      label: 'Verify OTP',
                      isLoading: isVerifyingOtp,
                      onPressed: () async {
                        final otpCode = otpControllers.map((c) => c.text).join();
                        if (otpCode.length != 6) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Enter the 6 digit verification code.')),
                          );
                          return;
                        }
                        setModalState(() => isVerifyingOtp = true);
                        final res = await ApiService.verifyFactor2Otp(
                          email: identifier,
                          otp: otpCode,
                        );
                        if (!modalContext.mounted) return;
                        setModalState(() => isVerifyingOtp = false);

                        if (res['success'] == true) {
                          Navigator.of(modalContext).pop();
                          if (mounted) {
                            _completeLogin(
                              res,
                              identifier,
                              plainPassword: _passwordController.text,
                            );
                          }
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(res['message'] ?? 'OTP verification failed')),
                          );
                        }
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  // FACTOR 3: TRANZFA SECURE PIN SHEET
  Future<void> _showFactor3PinModal() {
    final bankService = Provider.of<BankingService>(context, listen: false);
    final pinController = TextEditingController();
    final initialId = _credentialsController.text.trim().isNotEmpty
        ? _credentialsController.text.trim()
        : bankService.savedIdentifier;
    final idController = TextEditingController(text: initialId);
    bool isVerifyingPin = false;
    String? localError;

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        final t = TranzfaTokens.of(modalContext);
        return TranzfaModalDisposalScope(
          onDispose: () {
            pinController.dispose();
            idController.dispose();
          },
          child: StatefulBuilder(
            builder: (context, setModalState) {
              final currentId = idController.text.trim();
              return Container(
                padding: EdgeInsets.only(
                  top: 20,
                  left: 24,
                  right: 24,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                ),
                decoration: BoxDecoration(
                  color: t.card,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                  border: Border(top: BorderSide(color: t.border, width: 1)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: t.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Center(
                        child: TranzfaSvgIcon('lock', size: 24, color: t.jade),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Enter your security PIN',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      currentId.isNotEmpty
                          ? 'Enter the 4-digit PIN for $currentId'
                          : 'Enter your 4 digit account PIN to unlock.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textMuted,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      key: const Key('loginPinSheetField'),
                      controller: pinController,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      obscureText: true,
                      maxLength: 4,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textPrimary,
                        fontSize: 26,
                        letterSpacing: 12,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: t.surface,
                        hintText: '••••',
                        hintStyle: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textMuted.withOpacity(0.5),
                          fontSize: 26,
                          letterSpacing: 12,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: t.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(color: t.jade, width: 1.5),
                        ),
                      ),
                    ),
                    if (!_isLocalDemoMode && initialId.isEmpty) ...[
                      const SizedBox(height: 12),
                      TextField(
                        key: const Key('loginPinIdentifierField'),
                        controller: idController,
                        keyboardType: TextInputType.emailAddress,
                        onChanged: (_) => setModalState(() => localError = null),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontSize: 14,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Registered email or phone',
                          hintText: 'ada@okafor.ng or +234...',
                          filled: true,
                          fillColor: t.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: t.border),
                          ),
                        ),
                      ),
                    ],
                    if (localError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        localError!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.crimson,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    TranzfaPrimaryButton(
                      label: 'Sign in with PIN',
                      isLoading: isVerifyingPin,
                      onPressed: () async {
                        final enteredPin = pinController.text.trim();
                        final typedMainId = _credentialsController.text.trim();
                        final identifier = idController.text.trim().isNotEmpty
                            ? idController.text.trim()
                            : (typedMainId.isNotEmpty
                                ? typedMainId
                                : bankService.savedIdentifier);
                        if (_isLocalDemoMode ||
                            (bankService.requiresReauth &&
                                bankService.isDemoSession) ||
                            (kDebugMode &&
                                (identifier.isEmpty ||
                                    _isDemoCredentials(identifier)))) {
                          if (bankService.pinRateLimiter.isLocked) {
                            setModalState(
                              () => localError =
                                  'Too many PIN attempts. Wait ${bankService.pinRateLimiter.remainingCooldown().inSeconds}s.',
                            );
                            return;
                          }
                          final normalized = identifier.toLowerCase();
                          final matchesUser = identifier.isEmpty ||
                              normalized == _demoEmail ||
                              identifier == _demoPhone ||
                              (bankService.userEmail.isNotEmpty &&
                                  normalized ==
                                      bankService.userEmail.toLowerCase());
                          final validPin = bankService
                              .verifyTransactionPin(enteredPin);
                          if (matchesUser && validPin) {
                            Navigator.of(modalContext).pop();
                            if (!mounted) return;
                            if (bankService.requiresReauth &&
                                bankService.userFullName.isNotEmpty) {
                              bankService.unlockReauthSession();
                              Navigator.of(context).pushAndRemoveUntil(
                                MaterialPageRoute(
                                  builder: (_) => const DashboardScreen(),
                                ),
                                (_) => false,
                              );
                            } else {
                              _completeDemoLogin();
                            }
                          } else {
                            setModalState(
                              () => localError = bankService.pinRateLimiter.isLocked
                                  ? 'PIN locked. Try again in ${bankService.pinRateLimiter.remainingCooldown().inSeconds}s.'
                                  : 'Incorrect 4-digit PIN.',
                            );
                          }
                          return;
                        }
                        if (identifier.isEmpty) {
                          setModalState(
                            () => localError =
                                'Enter your registered email or phone number above.',
                          );
                          return;
                        }
                        if (enteredPin.length != 4) {
                          setModalState(
                            () => localError = 'Enter your 4-digit PIN.',
                          );
                          return;
                        }
                        setModalState(() {
                          isVerifyingPin = true;
                          localError = null;
                        });

                        final res = await ApiService.loginFactor1(
                          email: identifier,
                          password: '',
                          loginMethod: 'PIN',
                          pin: enteredPin,
                        );
                        if (!modalContext.mounted) return;
                        setModalState(() => isVerifyingPin = false);

                        if (res['success'] == true) {
                          _credentialsController.text = identifier;
                          Navigator.of(modalContext).pop();

                          if (!mounted) return;
                          if (res['requireOtp'] == true) {
                            _showFactor2OtpModal(
                              identifier,
                              res['otpRecipientMasked']?.toString() ?? identifier,
                              res['message']?.toString() ??
                                  'A verification code is required for this login.',
                            );
                          } else {
                            bankService.markServerPinSet(true);
                            _completeLogin(res, identifier);
                          }
                        } else {
                          setModalState(
                            () => localError = res['message']?.toString() ??
                                'PIN sign in failed.',
                          );
                        }
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  // TRANZFA BIOMETRIC UNLOCK SHEET (runs native Android BiometricPrompt + Passkey sign-in)
  Future<void> _handleBiometricLogin({bool isAutoTrigger = false}) async {
    final bankService = Provider.of<BankingService>(context, listen: false);
    final available = await BiometricService.canAuthenticate();
    if (!available) {
      if (!isAutoTrigger && mounted) _showBiometricInfoModal();
      return;
    }
    final verified = await BiometricService.authenticate(
      reason: 'Verify biometrics to sign in to Tranzfa',
      setLifecycleSuppress: bankService.setSuppressLifecycleLock,
    );
    if (!mounted) return;
    if (!verified) {
      if (!isAutoTrigger) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Biometric check cancelled. Use your PIN or password.'),
          ),
        );
      }
      return;
    }

    final typedId = _credentialsController.text.trim();
    final identifier =
        typedId.isNotEmpty ? typedId : bankService.savedIdentifier;

    if (_isLocalDemoMode ||
        (bankService.requiresReauth && bankService.isDemoSession) ||
        (kDebugMode &&
            (_isDemoCredentials(identifier) ||
                (identifier.isEmpty && !bankService.hasRegisteredAccount)))) {
      if (bankService.requiresReauth && bankService.userFullName.isNotEmpty) {
        bankService.unlockReauthSession();
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const DashboardScreen()),
          (_) => false,
        );
      } else {
        _completeDemoLogin();
      }
      return;
    }
    if (identifier.isEmpty) {
      _showBiometricInfoModal(
        customMessage:
            'Biometrics verified on your device. Enter your registered phone or email above, then tap Continue with biometrics again.',
      );
      return;
    }

    setState(() => _isLoading = true);
    Map<String, dynamic> res;
    String? usedSavedPassword;
    final hasMatchingSavedPassword = SecureVaultService.hasSavedPassword &&
        identifier.toLowerCase() ==
            SecureVaultService.savedIdentifier.trim().toLowerCase();

    if (hasMatchingSavedPassword) {
      usedSavedPassword = SecureVaultService.savedPassword;
      res = await ApiService.loginFactor1(
        email: identifier,
        password: usedSavedPassword,
      );
    } else {
      res = await ApiService.loginWithBiometricPasskey(
        identifier: identifier,
      );
    }
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (res['success'] == true) {
      if (res['requireOtp'] == true) {
        _showFactor2OtpModal(
          identifier,
          res['otpRecipientMasked']?.toString() ?? identifier,
          res['message']?.toString() ??
              'A verification code is required for this device.',
        );
      } else {
        _completeLogin(res, identifier, plainPassword: usedSavedPassword);
      }
    } else {
      _showBiometricInfoModal(
        customMessage: res['message']?.toString(),
      );
    }
  }

  void _showBiometricInfoModal({String? customMessage}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        final t = TranzfaTokens.of(modalContext);
        return Container(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: t.border, width: 1)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: t.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 24),
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: t.border),
                ),
                child: Center(
                  child: TranzfaSvgIcon('face', size: 52, color: t.jade),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Quick. Touchless. Yours.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: t.textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                customMessage ??
                    'Biometric unlock requires a registered device passkey. Sign in once with Password or PIN, then enable Biometrics in Profile.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  height: 1.45,
                  color: t.textMuted,
                ),
              ),
              const SizedBox(height: 24),
              TranzfaPrimaryButton(
                label: 'Use PIN instead',
                onPressed: () {
                  Navigator.of(modalContext).pop();
                  _showFactor3PinModal();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  String _timeGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning.';
    if (hour < 17) return 'Good afternoon.';
    return 'Good evening.';
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final canGoBack = Navigator.of(context).canPop() ||
        widget.allowBackToOnboarding ||
        bankService.hasRegisteredAccount;

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              TranzfaBackHeader(
                title: 'Welcome back',
                showBackButton: canGoBack,
                onBack: () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const OnboardingScreen()),
                    );
                  }
                },
                padding: EdgeInsets.fromLTRB(
                  canGoBack ? 14 : 20,
                  8,
                  16,
                  8,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: t.isDark
                          ? 'Switch to Light Mode'
                          : 'Switch to Dark Mode',
                      constraints:
                          const BoxConstraints(minWidth: 36, minHeight: 36),
                      padding: EdgeInsets.zero,
                      onPressed: () => bankService.setThemePreference(
                        t.isDark
                            ? AppThemePreference.light
                            : AppThemePreference.dark,
                      ),
                      icon: Icon(
                        t.isDark
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                        color: t.textAccent,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TranzfaGradientCard(
                        radius: 20,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const TranzfaMark(size: 40),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _timeGreeting(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: -0.36,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        'Sign in securely — zero queues, 24/7 digital banking.',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          color: Colors.white
                                              .withValues(alpha: 0.8),
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            GestureDetector(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const SupportCenterScreen(),
                                ),
                              ),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.18),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.support_agent_rounded,
                                      size: 15,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '24/7 Support',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color:
                                            Colors.white.withValues(alpha: 0.94),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      AutofillGroup(
                        child: Column(
                          children: [
                            TranzfaSurfaceCard(
                              padding:
                                  const EdgeInsets.fromLTRB(15, 12, 15, 10),
                              radius: 14,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Phone number or email',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: t.textMuted,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  TextField(
                                    controller: _credentialsController,
                                    autofillHints: const [
                                      AutofillHints.username,
                                      AutofillHints.email,
                                    ],
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: t.textPrimary,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    decoration: InputDecoration(
                                      filled: false,
                                      isDense: true,
                                      hintText: 'ada@okafor.ng or +234...',
                                      hintStyle: TextStyle(
                                        fontFamily: 'Inter',
                                        color:
                                            t.textMuted.withValues(alpha: 0.7),
                                        fontSize: 14.5,
                                      ),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              vertical: 4),
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            TranzfaSurfaceCard(
                              padding:
                                  const EdgeInsets.fromLTRB(15, 12, 15, 10),
                              radius: 14,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Password',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: t.textMuted,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: _passwordController,
                                          obscureText: !_isPasswordVisible,
                                          autofillHints: const [
                                            AutofillHints.password,
                                          ],
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            color: t.textPrimary,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          decoration: InputDecoration(
                                            filled: false,
                                            isDense: true,
                                            hintText: '••••••••••••',
                                            hintStyle: TextStyle(
                                              fontFamily: 'Inter',
                                              color: t.textMuted
                                                  .withValues(alpha: 0.7),
                                              fontSize: 14.5,
                                            ),
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                    vertical: 4),
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                          ),
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: () => setState(
                                          () => _isPasswordVisible =
                                              !_isPasswordVisible,
                                        ),
                                        child: Text(
                                          _isPasswordVisible ? 'Hide' : 'Show',
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            color: t.textAccent,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(
                                () => _rememberCredentials =
                                    !_rememberCredentials,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: Checkbox(
                                      value: _rememberCredentials,
                                      onChanged: (v) => setState(
                                        () => _rememberCredentials = v ?? true,
                                      ),
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      'Save password & biometrics',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: t.textPrimary,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: GestureDetector(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const ForgotPasswordScreen(),
                                ),
                              ),
                              child: Text(
                                'Forgot password?',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textAccent,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      TranzfaPrimaryButton(
                        label: 'Log In',
                        isLoading: _isLoading,
                        onPressed: _handleLogin,
                      ),

                      if (kDebugMode) ...[
                        const SizedBox(height: 10),
                        TranzfaSecondaryButton(
                          label: 'Demo Login (demo@tranzfa.test)',
                          iconName: 'bolt',
                          height: 48,
                          onPressed: _isLoading
                              ? null
                              : () {
                                  _credentialsController.text = _demoEmail;
                                  _passwordController.text = _demoPassword;
                                  _completeDemoLogin();
                                },
                        ),
                      ],

                      const SizedBox(height: 18),

                      TranzfaSurfaceCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Instant unlock options',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Use biometrics or your 4-digit banking PIN anytime.',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textMuted,
                                fontSize: 12.5,
                              ),
                            ),
                            const SizedBox(height: 14),
                            TranzfaSecondaryButton(
                              label: 'Continue with biometrics',
                              iconName: 'face',
                              height: 48,
                              onPressed: _handleBiometricLogin,
                            ),
                            const SizedBox(height: 10),
                            TranzfaSecondaryButton(
                              label: 'SIGN IN WITH PIN',
                              iconName: 'lock',
                              height: 48,
                              onPressed: _showFactor3PinModal,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      Center(
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'New to Tranzfa? ',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textMuted,
                                fontSize: 13.5,
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                      builder: (_) => const SignupFlowScreen()),
                                );
                              },
                              child: Text(
                                'Create account',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textAccent,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TranzfaSvgIcon('lock', size: 13, color: t.textMuted),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Protected by 3-factor bank security',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}
