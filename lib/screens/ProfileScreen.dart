import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/ApiService.dart';
import '../services/BankingService.dart';
import '../services/BiometricService.dart';
import '../services/PushNotificationService.dart';
import '../services/SecurityService.dart';
import '../theme/AppTheme.dart';
import '../widgets/TranzfaAccountDetailsModal.dart';
import '../widgets/TranzfaUi.dart';
import 'AiAssistantScreen.dart';
import 'CardlessWithdrawalScreen.dart';
import 'CardsScreen.dart';
import 'DashboardScreen.dart';
import 'InvoiceGeneratorScreen.dart';
import 'KycOverviewScreen.dart';
import 'LifestyleCollectionsScreen.dart';
import 'LoginScreen.dart';
import 'NqrPaymentScreen.dart';
import 'PersonalDetailsScreen.dart';
import 'SelfServiceScreens.dart';
import 'SendMoneyScreen.dart';
import 'SupportCenterScreen.dart';
import 'TransactionHistoryScreen.dart';
import 'TranzfaGlobalScreen.dart';

/// Tranzfa "More" Menu & Self-Service Hub styled in Royal Sapphire
/// and Brushed Gold for Nigerian Naira personal & business banking.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _marketingOptIn = false;
  bool _notificationsEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadConsent();
  }

  Future<void> _loadConsent() async {
    final marketing = await ApiService.getMarketingOptIn();
    if (!mounted) return;
    setState(() {
      _marketingOptIn = marketing == true;
      _notificationsEnabled = PushNotificationService.isAuthorized;
    });
  }

  Future<void> _setMarketingOptIn(bool value) async {
    setState(() => _marketingOptIn = value);
    final ok = await ApiService.setMarketingOptIn(value);
    if (!mounted) return;
    if (!ok && ApiService.baseUrl.isNotEmpty) {
      setState(() => _marketingOptIn = !value);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not update marketing consent'),
        ),
      );
    }
  }

  Future<void> _setPushNotifications(bool value) async {
    setState(() => _notificationsEnabled = value);
    if (value) {
      final granted = await PushNotificationService.requestPermission();
      if (granted) {
        final token = await PushNotificationService.getToken();
        if (token != null) await ApiService.registerPushToken(token);
      }
    } else {
      final token = await PushNotificationService.getToken();
      if (token != null) await ApiService.unregisterPushToken(token);
    }
  }

  void _showAccountDetailsModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const TranzfaAccountDetailsModal(),
    );
  }

  void _showChangePinModal() {
    final t = TranzfaTokens.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return TranzfaTextControllerScope(
          builder: (_, pinController) => Container(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              top: 20,
              left: 20,
              right: 20,
            ),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: t.textAccent, width: 2)),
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
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Change Transaction PIN',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Set a new 4-digit PIN for transfers, cards, and bills',
                  style: TextStyle(color: t.textMuted, fontSize: 12),
                ),
                const SizedBox(height: 18),
                Builder(
                  builder: (builderCtx) {
                    String confirmPin = '';
                    bool isSaving = false;
                    String? localError;
                    return StatefulBuilder(
                      builder: (modalCtx, setModalState) {
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: pinController,
                              obscureText: true,
                              keyboardType: TextInputType.number,
                              maxLength: 4,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'New 4 Digit PIN',
                                hintText: 'Avoid 1234 or repeated digits',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              obscureText: true,
                              keyboardType: TextInputType.number,
                              maxLength: 4,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onChanged: (v) => confirmPin = v.trim(),
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Confirm 4 Digit PIN',
                                hintText: 'Re-enter 4-digit PIN',
                              ),
                            ),
                            if (localError != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                localError!,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.crimson,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            TranzfaPrimaryButton(
                              label: 'Update PIN',
                              isLoading: isSaving,
                              onPressed: () async {
                                final pin = pinController.text.trim();
                                final confirm = confirmPin.isEmpty
                                    ? pin
                                    : confirmPin;
                                if (pin.length != 4 ||
                                    SecurityService.isWeakPin(pin)) {
                                  setModalState(
                                    () => localError =
                                        'Choose a stronger 4-digit PIN (avoid repeated or sequential digits like 1234).',
                                  );
                                  return;
                                }
                                if (pin != confirm) {
                                  setModalState(
                                    () => localError =
                                        'Transaction PIN entries do not match.',
                                  );
                                  return;
                                }

                                final bankService = Provider.of<BankingService>(
                                  context,
                                  listen: false,
                                );
                                if (ApiService.hasLiveSession) {
                                  setModalState(() {
                                    isSaving = true;
                                    localError = null;
                                  });
                                  final res = await ApiService.setTransactionPin(
                                    pin: pin,
                                    confirmPin: confirm,
                                  );
                                  if (!mounted) return;
                                  if (res['success'] != true) {
                                    setModalState(() {
                                      isSaving = false;
                                      localError =
                                          res['message']?.toString() ??
                                              'Failed to update PIN.';
                                    });
                                    return;
                                  }
                                }

                                final err = bankService.updateTransactionPin(
                                  pin,
                                );
                                if (!ctx.mounted || !mounted) return;
                                if (err == null) {
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Transaction PIN updated successfully!',
                                      ),
                                    ),
                                  );
                                } else {
                                  setModalState(() {
                                    isSaving = false;
                                    localError = err;
                                  });
                                }
                              },
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showChangePasswordModal() {
    final t = TranzfaTokens.of(context);
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    bool obscure = true;
    bool saving = false;
    String? localError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 34),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Change Password',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Keep your Tranzfa account secure with a strong password.',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: currentController,
                        obscureText: obscure,
                        decoration: InputDecoration(
                          labelText: 'Current Password',
                          suffixIcon: IconButton(
                            icon: Icon(
                              obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 18,
                              color: t.textMuted,
                            ),
                            onPressed: () =>
                                setModalState(() => obscure = !obscure),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: newController,
                        obscureText: obscure,
                        decoration: const InputDecoration(
                          labelText: 'New Password',
                          hintText: '8+ chars with upper, lower, number, symbol',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: confirmController,
                        obscureText: obscure,
                        decoration: const InputDecoration(
                          labelText: 'Confirm New Password',
                        ),
                      ),
                      if (localError != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          localError!,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: t.crimson,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      TranzfaPrimaryButton(
                        label: 'Update Password',
                        isLoading: saving,
                        onPressed: () async {
                          final curPwd = currentController.text;
                          final newPwd = newController.text;
                          final confirmPwd = confirmController.text;
                          if (curPwd.isEmpty ||
                              newPwd.isEmpty ||
                              confirmPwd.isEmpty) {
                            setModalState(
                              () => localError =
                                  'Complete all password fields to continue.',
                            );
                            return;
                          }
                          if (newPwd != confirmPwd) {
                            setModalState(
                              () => localError = 'New passwords do not match.',
                            );
                            return;
                          }

                          final bankService = Provider.of<BankingService>(
                            context,
                            listen: false,
                          );
                          if (ApiService.hasLiveSession) {
                            setModalState(() {
                              saving = true;
                              localError = null;
                            });
                            final res = await ApiService.changePassword(
                              currentPassword: curPwd,
                              newPassword: newPwd,
                              confirmPassword: confirmPwd,
                            );
                            if (!mounted || !ctx.mounted) return;
                            if (res['success'] == true) {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    res['message']?.toString() ??
                                        'Password updated successfully.',
                                  ),
                                ),
                              );
                            } else {
                              setModalState(() {
                                saving = false;
                                localError = res['message']?.toString() ??
                                    'Could not update password.';
                              });
                            }
                          } else {
                            if (!bankService.verifyDemoPassword(curPwd)) {
                              setModalState(
                                () => localError =
                                    'Current password is incorrect.',
                              );
                              return;
                            }
                            final err = bankService.updateDemoPassword(newPwd);
                            if (err == null) {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Password updated successfully!',
                                  ),
                                ),
                              );
                            } else {
                              setModalState(() => localError = err);
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      currentController.dispose();
      newController.dispose();
      confirmController.dispose();
    });
  }

  Future<void> _toggleBiometrics(bool enabled) async {
    final bankService = Provider.of<BankingService>(context, listen: false);
    if (!enabled) {
      bankService.setBiometricsEnabled(false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Biometric unlock disabled.')),
      );
      return;
    }

    final available = await BiometricService.canAuthenticate();
    if (!mounted) return;
    if (!available) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enroll fingerprint or face unlock in phone settings first.',
          ),
        ),
      );
      return;
    }

    final verified = await BiometricService.authenticate(
      reason: 'Confirm biometrics to enable Tranzfa passkey unlock',
      setLifecycleSuppress: bankService.setSuppressLifecycleLock,
    );
    if (!mounted) return;
    if (!verified) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Biometric verification cancelled or failed.'),
        ),
      );
      return;
    }

    bankService.setBiometricsEnabled(true);
    if (ApiService.hasLiveSession) {
      final reg = await ApiService.registerDevicePasskey();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            reg['success'] == true
                ? 'Biometrics & server passkey enabled!'
                : 'Biometrics enabled on device (server sync pending).',
          ),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Biometric unlock enabled!')),
    );
  }

  Future<void> _activatePendingBankAccount() async {
    final bankService = Provider.of<BankingService>(context, listen: false);
    if (!ApiService.hasLiveSession) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Oreban CBS activation is deferred until live banking backend is connected.',
          ),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Contacting Oreban CBS to generate NUBAN...')),
    );
    final res = await ApiService.openBankAccount();
    if (!mounted) return;
    if (res['success'] == true && res['profile'] is Map<String, dynamic>) {
      bankService.applyServerProfile(res['profile'] as Map<String, dynamic>);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ?? 'NUBAN account activated!',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ??
                'Oreban CBS is not yet connected. Try again once linked.',
          ),
        ),
      );
    }
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final sub = t.textMuted;
    final ngnNuban = bankService.ngnAccounts.first.accountNumber;

    return Scaffold(
      backgroundColor: t.bg,
      extendBody: true,
      floatingActionButton: const TranzfaFloatingAiButton(),
      bottomNavigationBar: TranzfaHomeNavBar(
        currentIndex: 3,
        onSelect: (index) {
          switch (index) {
            case 0:
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const DashboardScreen()),
              );
              break;
            case 1:
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => const SendMoneyScreen(asNavTab: true),
                ),
              );
              break;
            case 2:
              _push(const TranzfaGlobalScreen(asNavTab: true));
              break;
            case 3:
              break;
          }
        },
      ),
      body: TranzfaScaffoldBg(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              TranzfaBackHeader(
                title: 'More',
                onBack: () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) => const DashboardScreen(),
                      ),
                    );
                  }
                },
                onCall: () => _push(const SupportCenterScreen()),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 132),
                  child: Column(
                    children: [
                      // ── TRANZFA TOP IDENTITY + COPYABLE ACCOUNT CARD ──
                      TranzfaGradientCard(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                TranzfaProfileAvatar(
                                  key: const Key('profileMenuAvatar'),
                                  size: 52,
                                  avatarBytes: bankService.userAvatarBytes,
                                  borderRadius: 16,
                                  onTap: () => _push(
                                    const PersonalDetailsScreen(),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        bankService.userFullName.isNotEmpty
                                            ? bankService.userFullName
                                            : 'Tranzfa Member',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          color: Colors.white,
                                          fontSize: 17.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        bankService.userTag.isNotEmpty
                                            ? bankService.userTag
                                            : bankService.userEmail,
                                        maxLines: 1,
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
                                GestureDetector(
                                  onTap: () => _push(const KycOverviewScreen()),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color:
                                            Colors.white.withValues(alpha: 0.24),
                                      ),
                                    ),
                                    child: Text(
                                      bankService.activeKycTierInfo.badgeText,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      ngnNuban.isNotEmpty
                                          ? 'Account Number: $ngnNuban'
                                          : 'NUBAN Pending • Oreban CBS not linked',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    onTap: () {
                                      if (ngnNuban.isNotEmpty) {
                                        Clipboard.setData(
                                          ClipboardData(text: ngnNuban),
                                        );
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content:
                                                Text('NUBAN number copied!'),
                                          ),
                                        );
                                      } else {
                                        _activatePendingBankAccount();
                                      }
                                    },
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          ngnNuban.isNotEmpty
                                              ? Iconsax.copy
                                              : Iconsax.flash_1,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          ngnNuban.isNotEmpty
                                              ? 'Copy'
                                              : 'Activate',
                                          style: const TextStyle(
                                            fontFamily: 'Inter',
                                            color: Colors.white,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // ── TRANZFA FEATURED FREE AI INVOICING CARD ──
                      TranzfaSurfaceCard(
                        onTap: () => _push(const InvoiceGeneratorScreen()),
                        borderColor: t.isDark
                            ? Colors.white.withValues(alpha: 0.24)
                            : AppTheme.tranzfaBlue.withValues(alpha: 0.35),
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: t.iconBadgeDecoration(radius: 14),
                              child: Icon(
                                Icons.auto_awesome_rounded,
                                color: t.iconColor,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Tranzfa AI Invoicing',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: t.textPrimary,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Free • Create AI invoices & instant Naira pay links',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: t.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: t.jade,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'Free',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),

                      _sectionHeader('STATEMENTS & ACCOUNT', sub),
                      const SizedBox(height: 10),
                      _gridSection([
                        _gridTile(
                          t,
                          Iconsax.document_text,
                          'Statements & Reports',
                          'Filter ledger & download PDFs',
                          () => _push(const TransactionHistoryScreen()),
                        ),
                        _gridTile(
                          t,
                          Icons.account_balance_outlined,
                          'Account Details',
                          'Naira NUBAN & Tranzfa Tag',
                          _showAccountDetailsModal,
                        ),
                        _gridTile(
                          t,
                          Icons.verified_user_outlined,
                          'Account Limits & Upgrade',
                          bankService.activeKycTierInfo.title,
                          () => _push(const KycOverviewScreen()),
                        ),
                        _gridTile(
                          t,
                          Icons.person_outline_rounded,
                          'Personal Details',
                          'Photo & ${bankService.userEmail}',
                          () => _push(const PersonalDetailsScreen()),
                        ),
                      ]),
                      const SizedBox(height: 22),

                      _sectionHeader('PAYMENTS & CARDS', sub),
                      const SizedBox(height: 10),
                      _gridSection([
                        _gridTile(
                          t,
                          Icons.request_quote_outlined,
                          'AI Invoices & Payment Links',
                          'Free instant pay invoices',
                          () => _push(const InvoiceGeneratorScreen()),
                        ),
                        _gridTile(
                          t,
                          Iconsax.card,
                          'Saved Cards',
                          'Verve, Mastercard & virtual',
                          () => _push(const CardsScreen()),
                        ),
                        _gridTile(
                          t,
                          Iconsax.people,
                          'Saved Beneficiaries',
                          'Frequent bank recipients',
                          () => _push(const BeneficiariesScreen()),
                        ),
                        _gridTile(
                          t,
                          Iconsax.repeat,
                          'Scheduled Transfers',
                          'Recurring Naira autopay',
                          () => _push(const StandingInstructionsScreen()),
                        ),
                        _gridTile(
                          t,
                          Iconsax.scan_barcode,
                          'QR Pay (NQR)',
                          'Merchant QR payments',
                          () => _push(const NqrPaymentScreen()),
                        ),
                        _gridTile(
                          t,
                          Iconsax.money_send,
                          'Cardless Cash',
                          'ATM & Agent paycodes',
                          () => _push(const CardlessWithdrawalScreen()),
                        ),
                        _gridTile(
                          t,
                          Iconsax.ticket,
                          'Gov, Tax & Collections',
                          'Remita RRR, tuition & federal levies',
                          () => _push(const LifestyleCollectionsScreen()),
                        ),
                      ]),
                      const SizedBox(height: 22),

                      _sectionHeader('SECURITY', sub),
                      const SizedBox(height: 10),
                      _gridSection([
                        _gridTile(
                          t,
                          Iconsax.slider_horizontal_1,
                          'Transaction Limits',
                          'Daily & transfer caps',
                          () => _push(const TransactionLimitsScreen()),
                        ),
                        _gridTile(
                          t,
                          Iconsax.shield_tick,
                          'Soft Token (2FA)',
                          'Rotating 6-digit OTP',
                          () => _push(const SoftTokenScreen()),
                        ),
                        _gridTile(
                          t,
                          Icons.lock_outline_rounded,
                          'Change Transaction PIN',
                          'Update 4-digit PIN',
                          _showChangePinModal,
                        ),
                        _gridTile(
                          t,
                          Icons.password_rounded,
                          'Change Password',
                          'Update login password',
                          _showChangePasswordModal,
                        ),
                        _switchGridTile(
                          t,
                          Iconsax.eye_slash,
                          'Hide Balance',
                          bankService.hideBalancesByDefault,
                          (v) => bankService.togglePrivacyMode(v),
                        ),
                        _switchGridTile(
                          t,
                          Icons.fingerprint_rounded,
                          'Biometrics / Face ID',
                          bankService.biometricsEnabled,
                          _toggleBiometrics,
                        ),
                        _switchGridTile(
                          t,
                          Icons.notifications_outlined,
                          'Push Notifications',
                          _notificationsEnabled,
                          _setPushNotifications,
                        ),
                        _switchGridTile(
                          t,
                          Icons.campaign_outlined,
                          'Email Product Updates',
                          _marketingOptIn,
                          _setMarketingOptIn,
                        ),
                      ]),
                      const SizedBox(height: 22),

                      _sectionHeader('GET HELP', sub),
                      const SizedBox(height: 10),
                      _gridSection([
                        _gridTile(
                          t,
                          Iconsax.cpu,
                          'Tranzfa AI Assistant',
                          'Balances, invoices & help',
                          () => _push(const AiAssistantScreen()),
                        ),
                        _gridTile(
                          t,
                          Iconsax.warning_2,
                          'Report an Issue / Disputes',
                          'POS, card & transfer disputes',
                          () => _push(const DisputesScreen()),
                        ),
                        _gridTile(
                          t,
                          Iconsax.headphone,
                          'Support System',
                          '24/7 in-app call centre & AI email support',
                          () => _push(const SupportCenterScreen()),
                        ),
                      ]),
                      const SizedBox(height: 22),

                      _sectionHeader('APPEARANCE', sub),
                      const SizedBox(height: 10),
                      TranzfaSurfaceCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.palette_outlined, color: sub, size: 20),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Theme Mode',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: t.textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            TranzfaSegmentedTabs(
                              tabs: const ['System', 'Dark', 'Light'],
                              selectedIndex: switch (bankService.themePreference) {
                                AppThemePreference.system => 0,
                                AppThemePreference.dark => 1,
                                AppThemePreference.light => 2,
                              },
                              onChanged: (idx) {
                                bankService.setThemePreference(
                                  const [
                                    AppThemePreference.system,
                                    AppThemePreference.dark,
                                    AppThemePreference.light,
                                  ][idx],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),

                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: t.crimson, width: 1.2),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(26),
                            ),
                          ),
                          onPressed: () async {
                            final navigator = Navigator.of(context);
                            final pushToken =
                                await PushNotificationService.getToken();
                            if (pushToken != null) {
                              await ApiService.unregisterPushToken(pushToken);
                            }
                            await ApiService.logout();
                            bankService.logout();
                            if (!mounted) return;
                            navigator.pushAndRemoveUntil(
                              MaterialPageRoute(
                                builder: (_) => const LoginScreen(),
                              ),
                              (route) => false,
                            );
                          },
                          icon: Icon(
                            Icons.logout_rounded,
                            color: t.crimson,
                            size: 18,
                          ),
                          label: Text(
                            'Sign Out',
                            style: TextStyle(
                              color: t.crimson,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Deposits insured by NDIC • Pure Naira digital banking',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textMuted,
                          fontSize: 11,
                        ),
                      ),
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

  Widget _sectionHeader(String title, Color sub) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: TextStyle(
          fontFamily: 'Inter',
          color: sub,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.1,
        ),
      ),
    );
  }

  Widget _gridSection(List<Widget> cards) {
    final rows = <Widget>[];
    for (int i = 0; i < cards.length; i += 2) {
      final hasSecond = i + 1 < cards.length;
      rows.add(
        Padding(
          padding: EdgeInsets.only(bottom: i + 2 < cards.length ? 10 : 0),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: hasSecond
                  ? [
                      Expanded(child: cards[i]),
                      const SizedBox(width: 10),
                      Expanded(child: cards[i + 1]),
                    ]
                  : [Expanded(child: cards[i])],
            ),
          ),
        ),
      );
    }
    return Column(children: rows);
  }

  Widget _gridTile(
    TranzfaTokens t,
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) {
    return TranzfaSurfaceCard(
      onTap: onTap,
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: t.iconBadgeDecoration(radius: 12),
                alignment: Alignment.center,
                child: Icon(icon, color: t.iconColor, size: 18),
              ),
              Icon(Icons.chevron_right_rounded, color: t.textMuted, size: 18),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textPrimary,
              fontSize: 13.5,
              height: 1.2,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textMuted,
              fontSize: 11,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _switchGridTile(
    TranzfaTokens t,
    IconData icon,
    String title,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return TranzfaSurfaceCard(
      onTap: () => onChanged(!value),
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: t.iconBadgeDecoration(radius: 12, active: value),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  color: value ? Colors.white : t.iconColor,
                  size: 18,
                ),
              ),
              Transform.scale(
                scale: 0.78,
                alignment: Alignment.centerRight,
                child: Switch.adaptive(
                  value: value,
                  onChanged: onChanged,
                  activeThumbColor: t.iconColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textPrimary,
              fontSize: 13.5,
              height: 1.2,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value ? 'Enabled' : 'Off',
            style: TextStyle(
              fontFamily: 'Inter',
              color: value ? t.jade : t.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
