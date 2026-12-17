import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'screens/DashboardScreen.dart';
import 'screens/LoginScreen.dart';
import 'screens/OnboardingScreen.dart';
import 'services/ApiService.dart';
import 'services/BankingService.dart';
import 'services/BiometricService.dart';
import 'services/PushNotificationService.dart';
import 'services/SecureVaultService.dart';
import 'theme/AppTheme.dart';
import 'widgets/TranzfaUi.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SecureVaultService.initialize();
  unawaited(ApiService.warmUpBackend());
  await PushNotificationService.initialize();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => BankingService()),
      ],
      child: const TranzfaApp(),
    ),
  );
}

class TranzfaApp extends StatefulWidget {
  final bool showSplash;

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static const Duration idleAutoLockTimeout = Duration(minutes: 2);

  const TranzfaApp({
    super.key,
    this.showSplash = true,
  });

  @override
  State<TranzfaApp> createState() => _TranzfaAppState();
}

class _TranzfaAppState extends State<TranzfaApp> with WidgetsBindingObserver {
  Timer? _idleLockTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _idleLockTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _resetIdleTimer() {
    _idleLockTimer?.cancel();
    final bankService = Provider.of<BankingService>(context, listen: false);
    if (!bankService.isLoggedIn || bankService.requiresResumeUnlock) return;
    _idleLockTimer =
        Timer(TranzfaApp.idleAutoLockTimeout, _lockDueToInactivity);
  }

  void _lockDueToInactivity() {
    if (!mounted) return;
    final bankService = Provider.of<BankingService>(context, listen: false);
    if (bankService.isLoggedIn && !bankService.suppressLifecycleLock) {
      bankService.lockForResume();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bankService = Provider.of<BankingService>(context, listen: false);
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _idleLockTimer?.cancel();
      if (bankService.isLoggedIn && !bankService.suppressLifecycleLock) {
        // Preserve active route and form fields underneath while requiring
        // biometrics or password to resume when returning to the minimized app.
        bankService.lockForResume();
      }
    } else if (state == AppLifecycleState.detached) {
      // Complete exit clears active session and resets navigation stack so reopening does not resume where stopped.
      _idleLockTimer?.cancel();
      ApiService.clearSession();
      bankService.logout();
      TranzfaApp.navigatorKey.currentState?.pushAndRemoveUntil(
        PageRouteBuilder(
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, __, ___) => LoginScreen(
            allowBackToOnboarding: bankService.hasRegisteredAccount,
          ),
        ),
        (_) => false,
      );
    } else if (state == AppLifecycleState.resumed) {
      _resetIdleTimer();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _resetIdleTimer(),
      child: MaterialApp(
        navigatorKey: TranzfaApp.navigatorKey,
        scaffoldMessengerKey: PushNotificationService.messengerKey,
        title: 'Tranzfa Nigeria Banking',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: Provider.of<BankingService>(context).themeMode,
        builder: (context, child) {
          return Consumer<BankingService>(
            builder: (ctx, bankService, _) {
              return Stack(
                children: [
                  if (child != null) child,
                  if (bankService.isLoggedIn &&
                      bankService.requiresResumeUnlock)
                    Positioned.fill(
                      child: Overlay(
                        initialEntries: [
                          OverlayEntry(
                            builder: (_) => const _BiometricResumeGuard(),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          );
        },
        home: Consumer<BankingService>(
          builder: (context, bankService, child) {
            if (bankService.isLoggedIn) {
              return const DashboardScreen();
            }
            if (bankService.requiresReauth ||
                bankService.hasRegisteredAccount ||
                !widget.showSplash) {
              return LoginScreen(
                allowBackToOnboarding: bankService.hasRegisteredAccount,
              );
            }
            return const OnboardingScreen();
          },
        ),
      ),
    );
  }
}

class _BiometricResumeGuard extends StatefulWidget {
  const _BiometricResumeGuard();

  @override
  State<_BiometricResumeGuard> createState() => _BiometricResumeGuardState();
}

class _BiometricResumeGuardState extends State<_BiometricResumeGuard>
    with WidgetsBindingObserver {
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isUnlocking = false;
  bool _autoPrompted = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _autoTriggerBiometricsIfReady();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _passwordController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bankService = Provider.of<BankingService>(context, listen: false);
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (!bankService.suppressLifecycleLock) {
        _autoPrompted = false;
      }
    } else if (state == AppLifecycleState.resumed) {
      _autoTriggerBiometricsIfReady();
    }
  }

  Future<void> _autoTriggerBiometricsIfReady() async {
    if (!mounted || _isUnlocking || _autoPrompted) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
      return;
    }
    final bankService = Provider.of<BankingService>(context, listen: false);
    if (!bankService.biometricsEnabled) return;
    final canBio = await BiometricService.canAuthenticate();
    if (!mounted || !canBio || _isUnlocking || _autoPrompted) return;
    _autoPrompted = true;
    await _unlockWithBiometrics();
  }

  Future<void> _unlockWithBiometrics() async {
    if (_isUnlocking) return;
    final bankService = Provider.of<BankingService>(context, listen: false);
    if (!bankService.biometricsEnabled) {
      setState(() {
        _errorMessage =
            'Biometrics are disabled in Profile. Unlock with your password.';
      });
      return;
    }
    setState(() {
      _isUnlocking = true;
      _errorMessage = null;
    });

    final verified = await BiometricService.authenticate(
      reason: 'Verify biometrics to continue where you stopped',
      setLifecycleSuppress: bankService.setSuppressLifecycleLock,
    );
    if (!mounted) return;

    if (verified) {
      if (!bankService.isDemoSession && ApiService.hasAuthBackend) {
        if (ApiService.hasFreshAccessToken()) {
          if (!mounted) return;
          setState(() => _isUnlocking = false);
          bankService.unlockResumedSession();
          unawaited(ApiService.refreshSession().then((ok) {
            if (ok) unawaited(bankService.refreshTransactions());
          }));
          return;
        }
        await ApiService.refreshSession();
      }
      if (!mounted) return;
      setState(() => _isUnlocking = false);
      bankService.unlockResumedSession();
      if (!bankService.isDemoSession && ApiService.hasLiveSession) {
        unawaited(bankService.refreshTransactions());
      }
    } else {
      setState(() {
        _isUnlocking = false;
        _errorMessage =
            'Biometric check cancelled. Tap Verify Biometrics or enter your password.';
      });
    }
  }

  Future<void> _unlockWithPassword() async {
    if (_isUnlocking) return;
    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() => _errorMessage = 'Enter your password to continue.');
      return;
    }

    final bankService = Provider.of<BankingService>(context, listen: false);
    setState(() {
      _isUnlocking = true;
      _errorMessage = null;
    });

    if (bankService.isDemoSession || !ApiService.hasAuthBackend) {
      final ok = bankService.verifyDemoPassword(password);
      if (!mounted) return;
      if (ok) {
        _passwordController.clear();
        setState(() => _isUnlocking = false);
        bankService.unlockResumedSession();
      } else {
        setState(() {
          _isUnlocking = false;
          _errorMessage = bankService.loginRateLimiter.isLocked
              ? 'Too many attempts. Locked temporarily.'
              : 'Incorrect password. Please try again.';
        });
      }
      return;
    }

    final identifier = bankService.userEmail.isNotEmpty
        ? bankService.userEmail
        : bankService.userPhone;
    final res = await ApiService.loginFactor1(
      email: identifier,
      password: password,
    );
    if (!mounted) return;
    if (res['success'] == true) {
      _passwordController.clear();
      setState(() => _isUnlocking = false);
      bankService.unlockResumedSession();
    } else {
      setState(() {
        _isUnlocking = false;
        _errorMessage = res['message']?.toString() ?? 'Incorrect password.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final displayName = bankService.userFullName.isNotEmpty
        ? bankService.userFullName
        : 'Tranzfa Member';

    return PopScope(
      canPop: false,
      child: Material(
        color: t.bg,
        child: TranzfaScaffoldBg(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const TranzfaMark(size: 56),
                    const SizedBox(height: 18),
                    Text(
                      'Welcome back, $displayName',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textPrimary,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Verify biometrics or your password to continue where you stopped.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textMuted,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 22),
                    TranzfaSurfaceCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (bankService.biometricsEnabled) ...[
                            TranzfaPrimaryButton(
                              key: const Key('resumeUnlockBiometricsBtn'),
                              label: 'Verify Biometrics',
                              iconName: 'face',
                              isLoading: _isUnlocking,
                              onPressed: _unlockWithBiometrics,
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(child: Divider(color: t.border)),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    'OR USE PASSWORD',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: t.textMuted,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Expanded(child: Divider(color: t.border)),
                              ],
                            ),
                            const SizedBox(height: 16),
                          ],
                          TextField(
                            key: const Key('resumeUnlockPasswordField'),
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _unlockWithPassword(),
                            decoration: InputDecoration(
                              labelText: 'Account Password',
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 18,
                                  color: t.textMuted,
                                ),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                            ),
                          ),
                          if (_errorMessage != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              _errorMessage!,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.crimson,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          TranzfaSecondaryButton(
                            key: const Key('resumeUnlockPasswordBtn'),
                            label: 'Continue with Password',
                            iconName: 'lock',
                            height: 48,
                            onPressed: _isUnlocking ? null : _unlockWithPassword,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: () {
                        ApiService.logout();
                        bankService.logout();
                        TranzfaApp.navigatorKey.currentState
                            ?.pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => LoginScreen(
                              allowBackToOnboarding:
                                  bankService.hasRegisteredAccount,
                              autoPromptBiometrics: false,
                            ),
                          ),
                          (_) => false,
                        );
                      },
                      child: Text(
                        'Sign Out Completely',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.crimson,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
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
