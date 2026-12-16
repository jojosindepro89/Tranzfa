import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../models/BankingModels.dart';
import '../services/ApiService.dart';
import '../services/BankingService.dart';
import '../theme/AppTheme.dart';
import '../widgets/TranzfaCardStack.dart';
import '../widgets/TranzfaUi.dart';
import 'DashboardScreen.dart';
import 'TransactionReceiptScreen.dart';

class CardsScreen extends StatefulWidget {
  final int initialFilterIndex;
  final int initialSelectedIndex;

  const CardsScreen({
    super.key,
    this.initialFilterIndex = 0,
    this.initialSelectedIndex = 0,
  });

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen> with WidgetsBindingObserver {
  int _filterIndex = 0; // 0: All Deck (3), 1: Physical, 2: Virtual
  int _selectedCardIndex = 0;
  bool _showDetails = false;
  String _previewFundingCurrency = 'USDC';
  Timer? _autoMaskTimer;

  @override
  void initState() {
    super.initState();
    _filterIndex = widget.initialFilterIndex;
    _selectedCardIndex = widget.initialSelectedIndex;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _autoMaskTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _showDetails) {
      _autoMaskTimer?.cancel();
      setState(() => _showDetails = false);
    }
  }

  void _toggleRevealDetails() {
    _autoMaskTimer?.cancel();
    setState(() => _showDetails = !_showDetails);
    if (_showDetails) {
      _autoMaskTimer = Timer(const Duration(seconds: 30), () {
        if (mounted && _showDetails) {
          setState(() => _showDetails = false);
        }
      });
    }
  }

  // Fallback showcase state when viewing unauthenticated preview
  bool _previewFrozen = false;
  double _previewDaily = 500000;
  double _previewMonthly = 2000000;
  double _previewAtm = 150000;
  double _previewWeb = 300000;
  bool _previewWebEnabled = true;
  bool _previewAtmEnabled = true;
  bool _previewPosEnabled = true;
  bool _previewIntlEnabled = false;

  // Auth & Terminal Controls
  bool _biometricEnabled = true;
  bool _contactlessEnabled = true;
  bool _twoFAEnabled = false;

  bool _isDollarCard(TranzfaCard card) =>
      card.fundingCurrency.toUpperCase() != 'NGN';

  String _formatCompactAmount(double v, {String currency = 'NGN'}) {
    final sym = currency.toUpperCase() == 'NGN' ? '₦' : '\$';
    if (v >= 1000000) {
      final m = v / 1000000;
      return '$sym${m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toStringAsFixed(1)}M';
    }
    if (v >= 1000) {
      final k = v / 1000;
      return '$sym${k == k.roundToDouble() ? k.toStringAsFixed(0) : k.toStringAsFixed(1)}K';
    }
    return '$sym${v.toStringAsFixed(0)}';
  }

  String _formatWholeCurrency(double v, {String currency = 'NGN'}) {
    final sym = currency.toUpperCase() == 'NGN' ? '₦' : '\$';
    final s = v.toStringAsFixed(0).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '$sym$s';
  }

  List<TranzfaCard> _resolveDeckCards(BankingService bankService) {
    final source = bankService.cards.isNotEmpty
        ? bankService.cards
        : _buildPreviewShowcaseCards(bankService);
    return switch (_filterIndex) {
      1 => source.where((c) => !c.isVirtual).toList(),
      2 => source.where((c) => c.isVirtual).toList(),
      _ => source,
    };
  }

  List<TranzfaCard> _buildPreviewShowcaseCards(BankingService bankService) {
    final holder = bankService.userFullName.trim().isNotEmpty
        ? bankService.userFullName.trim()
        : 'TRANZFA MEMBER';
    final maskPreview = bankService.isLoggedIn && !bankService.isDemoSession;
    return [
      TranzfaCard(
        id: 'previewVerve',
        cardHolderName: holder,
        cardNumber: maskPreview ? '•••• •••• •••• 0000' : '5061 0519 8842 4821',
        expiryDate: maskPreview ? '••/••' : '09/28',
        cvv: maskPreview ? '•••' : '418',
        cardType: 'VERVE DEBIT',
        brand: 'VERVE',
        isVirtual: false,
        isFrozen: _previewFrozen,
        monthlyLimit: _previewMonthly,
        dailyLimit: _previewDaily,
        atmLimit: _previewAtm,
        webLimit: _previewWeb,
        webEnabled: _previewWebEnabled,
        atmEnabled: _previewAtmEnabled,
        posEnabled: _previewPosEnabled,
        internationalEnabled: _previewIntlEnabled,
        currentSpent: 84500,
      ),
      TranzfaCard(
        id: 'previewMastercardGold',
        cardHolderName: holder,
        cardNumber: '5399 8314 7021 8094',
        expiryDate: '12/29',
        cvv: '729',
        cardType: 'GOLD ASSET',
        brand: 'MASTERCARD',
        isVirtual: false,
        isGoldTier: true,
        monthlyLimit: 3500000,
        dailyLimit: 1000000,
        atmLimit: 250000,
        webLimit: 800000,
        internationalEnabled: true,
        currentSpent: 142000,
      ),
      TranzfaCard(
        id: 'previewVisaGlobal',
        cardHolderName: holder,
        cardNumber: '4532 7108 6639 9142',
        expiryDate: '07/30',
        cvv: '604',
        cardType: 'VIRTUAL GLOBAL',
        brand: 'VISA',
        fundingCurrency: _previewFundingCurrency,
        isVirtual: true,
        monthlyLimit: 2500,
        dailyLimit: 1000,
        atmLimit: 0,
        atmEnabled: false,
        webLimit: 750,
        internationalEnabled: true,
        currentSpent: 120,
        cashbackBalanceUsd: 14.50,
        rewardPoints: 1450,
      ),
    ];
  }

  bool _isPersistedCard(BankingService bankService, TranzfaCard card) =>
      bankService.cards.any((c) => c.id == card.id);

  void _copyCardPan(TranzfaCard card) {
    if (!_showDetails) {
      _showSuccessSnack('Tap Reveal first to verify and copy card details.');
      return;
    }
    final pan = card.cardNumber.replaceAll(' ', '');
    Clipboard.setData(ClipboardData(text: pan));
    _showSuccessSnack(
      '${card.brand} card ending ${pan.length >= 4 ? pan.substring(pan.length - 4) : pan} copied securely.',
    );
  }

  void _toggleFreeze(BankingService bankService, TranzfaCard card) {
    if (_isPersistedCard(bankService, card)) {
      bankService.toggleCardFreeze(card.id);
    } else {
      setState(() => _previewFrozen = !_previewFrozen);
    }
    _showSuccessSnack(
      card.isFrozen
          ? '${card.brand} card reactivated'
          : '${card.brand} card temporarily frozen',
    );
  }

  void _applyCardLimits(
    BankingService bankService,
    TranzfaCard card, {
    required double daily,
    required double monthly,
    required double atm,
    required double web,
  }) {
    if (_isPersistedCard(bankService, card)) {
      bankService.updateCardControls(
        cardId: card.id,
        dailyLimit: daily,
        monthlyLimit: monthly,
        atmLimit: atm,
        webLimit: web,
      );
    } else {
      setState(() {
        _previewDaily = daily;
        _previewMonthly = monthly;
        _previewAtm = atm;
        _previewWeb = web;
      });
    }
  }

  void _applyCardChannelToggle(
    BankingService bankService,
    TranzfaCard card, {
    bool? webEnabled,
    bool? atmEnabled,
    bool? posEnabled,
    bool? internationalEnabled,
  }) {
    if (_isPersistedCard(bankService, card)) {
      bankService.updateCardControls(
        cardId: card.id,
        webEnabled: webEnabled,
        atmEnabled: atmEnabled,
        posEnabled: posEnabled,
        internationalEnabled: internationalEnabled,
      );
    } else {
      setState(() {
        if (webEnabled != null) _previewWebEnabled = webEnabled;
        if (atmEnabled != null) _previewAtmEnabled = atmEnabled;
        if (posEnabled != null) _previewPosEnabled = posEnabled;
        if (internationalEnabled != null) {
          _previewIntlEnabled = internationalEnabled;
        }
      });
    }
  }

  int _computeSecurityScore(TranzfaCard card) {
    int score = 25;
    if (_biometricEnabled) score += 25;
    if (_twoFAEnabled) score += 25;
    if (!card.atmEnabled) score += 8;
    if (!_contactlessEnabled) score += 7;
    if (!card.internationalEnabled) score += 5;
    if (card.isFrozen) score += 5;
    return score.clamp(30, 99);
  }

  void _showIssueCardModal() {
    String selectedCardType = 'VIRTUAL';
    String selectedCardBrand = 'MASTERCARD';
    bool isLoading = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final t = TranzfaTokens.of(ctx);
        return StatefulBuilder(
          builder: (ctx, setModal) {
            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              decoration: BoxDecoration(
                color: t.card,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border(top: BorderSide(color: t.textAccent, width: 2)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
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
                    const SizedBox(height: 20),
                    Text(
                      'Issue New Payment Card',
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Add a Verve, Gold Mastercard, or Visa card to your deck',
                      style: TextStyle(color: t.textMuted, fontSize: 13),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'CARD FORMAT',
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _issueTypeTile(
                          t: t,
                          icon: Iconsax.card,
                          title: 'Virtual Card',
                          subtitle: 'Instant checkout',
                          selected: selectedCardType == 'VIRTUAL',
                          onTap: () =>
                              setModal(() => selectedCardType = 'VIRTUAL'),
                        ),
                        const SizedBox(width: 12),
                        _issueTypeTile(
                          t: t,
                          icon: Iconsax.card_pos,
                          title: 'Physical Debit',
                          subtitle: 'Nationwide delivery',
                          selected: selectedCardType == 'PHYSICAL',
                          onTap: () =>
                              setModal(() => selectedCardType = 'PHYSICAL'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'CARD NETWORK',
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: ['VERVE', 'MASTERCARD', 'VISA'].map((brand) {
                        final selected = selectedCardBrand == brand;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () =>
                                setModal(() => selectedCardBrand = brand),
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: selected
                                    ? t.textAccent.withValues(alpha: 0.16)
                                    : t.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: selected ? t.textAccent : t.border,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  brand,
                                  style: TextStyle(
                                    color: selected
                                        ? t.textAccent
                                        : t.textPrimary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 26),
                    TranzfaPrimaryButton(
                      label: 'Confirm & Issue Card',
                      isLoading: isLoading,
                      onPressed: () async {
                        setModal(() => isLoading = true);
                        final bankService = Provider.of<BankingService>(
                          context,
                          listen: false,
                        );
                        final res = await ApiService.issuePaymentCard(
                          cardBrand: selectedCardBrand,
                          cardType: selectedCardType,
                          cardholderName: bankService.userFullName,
                        );
                        if (!context.mounted) return;
                        final data = res['data'];
                        final cardNumber = data is Map<String, dynamic>
                            ? (data['maskedPan'] ??
                                    data['masked_pan'] ??
                                    data['card_number'] ??
                                    '•••• •••• •••• ••••')
                                .toString()
                            : '•••• •••• •••• ••••';
                        if (res['success'] == true) {
                          bankService.addCard(
                            TranzfaCard(
                              id: data is Map<String, dynamic>
                                  ? (data['id']?.toString() ?? 'issued-card')
                                  : 'issued-card',
                              cardNumber: cardNumber,
                              expiryDate: data is Map<String, dynamic>
                                  ? (data['expiry']?.toString() ?? '••/••')
                                  : '••/••',
                              cvv: '•••',
                              cardHolderName: bankService.userFullName,
                              cardType: selectedCardBrand == 'MASTERCARD'
                                  ? 'GOLD ASSET'
                                  : '$selectedCardType $selectedCardBrand',
                              brand: selectedCardBrand,
                              isVirtual: selectedCardType == 'VIRTUAL',
                              isGoldTier: selectedCardBrand == 'MASTERCARD',
                              monthlyLimit: 2000000.0,
                              currentSpent: 0.0,
                            ),
                          );
                          setState(() => _selectedCardIndex = 0);
                          if (ctx.mounted) Navigator.pop(ctx);
                          _showSuccessSnack('Card added to your stacked vault.');
                        } else {
                          if (ctx.mounted) {
                            setModal(() => isLoading = false);
                          }
                          _showSuccessSnack(
                            res['message']?.toString() ??
                                'Card issuance is not available yet.',
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _issueTypeTile({
    required TranzfaTokens t,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: selected
                ? t.textAccent.withValues(alpha: 0.14)
                : t.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? t.textAccent : t.border),
          ),
          child: Column(
            children: [
              Icon(icon, color: selected ? t.textAccent : t.textMuted, size: 24),
              const SizedBox(height: 6),
              Text(
                title,
                style: TextStyle(
                  color: t.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(color: t.textMuted, fontSize: 10.5),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showResetPinModal() {
    final List<String> newPin = [];
    final List<String> confirmPin = [];
    bool isConfirmStep = false;
    bool pinError = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            final List<String> activePin = isConfirmStep ? confirmPin : newPin;
            final title = isConfirmStep ? 'Confirm New PIN' : 'Enter New PIN';
            final subtitle = isConfirmStep
                ? 'Re-enter your 4-digit card PIN to confirm'
                : 'Choose a secure 4-digit PIN for ATM & POS use';

            void onKey(String digit) {
              if (activePin.length >= 4) return;
              setModal(() {
                activePin.add(digit);
                pinError = false;
              });
              if (activePin.length == 4) {
                if (!isConfirmStep) {
                  Future.delayed(const Duration(milliseconds: 180), () {
                    if (ctx.mounted) {
                      setModal(() => isConfirmStep = true);
                    }
                  });
                } else {
                  final bankService =
                      Provider.of<BankingService>(context, listen: false);
                  final messenger = ScaffoldMessenger.of(context);
                  Future.delayed(const Duration(milliseconds: 180), () {
                    if (!ctx.mounted) return;
                    if (newPin.join() == confirmPin.join()) {
                      final err = bankService.updateTransactionPin(newPin.join());
                      if (err != null) {
                        setModal(() {
                          newPin.clear();
                          confirmPin.clear();
                          isConfirmStep = false;
                          pinError = true;
                        });
                        messenger.showSnackBar(
                          SnackBar(content: Text(err)),
                        );
                        return;
                      }
                      Navigator.pop(ctx);
                      _showSuccessSnack('Card & wallet PIN updated securely.');
                    } else {
                      setModal(() {
                        confirmPin.clear();
                        pinError = true;
                      });
                    }
                  });
                }
              }
            }

            void onDelete() {
              if (activePin.isNotEmpty) {
                setModal(() {
                  activePin.removeLast();
                  pinError = false;
                });
              }
            }

            final t = TranzfaTokens.of(ctx);
            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              decoration: BoxDecoration(
                color: t.card,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border(top: BorderSide(color: t.textAccent, width: 2)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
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
                    const SizedBox(height: 20),
                    Text(
                      title,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: TextStyle(color: t.textMuted, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 26),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(4, (i) {
                        final filled = i < activePin.length;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                          width: filled ? 18 : 16,
                          height: filled ? 18 : 16,
                          decoration: BoxDecoration(
                            color: pinError
                                ? t.crimson
                                : (filled ? t.textAccent : t.border),
                            shape: BoxShape.circle,
                          ),
                        );
                      }),
                    ),
                    if (pinError) ...[
                      const SizedBox(height: 12),
                      Text(
                        'PINs do not match. Try again.',
                        style: TextStyle(color: t.crimson, fontSize: 13),
                      ),
                    ],
                    const SizedBox(height: 26),
                    for (final row in [
                      ['1', '2', '3'],
                      ['4', '5', '6'],
                      ['7', '8', '9'],
                      ['', '0', 'del'],
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: row.map((k) {
                            if (k.isEmpty) {
                              return const SizedBox(width: 80, height: 54);
                            }
                            return GestureDetector(
                              onTap: () {
                                HapticFeedback.lightImpact();
                                if (k == 'del') {
                                  onDelete();
                                } else {
                                  onKey(k);
                                }
                              },
                              child: Container(
                                width: 80,
                                height: 54,
                                decoration: t.tileDecoration(radius: 16),
                                alignment: Alignment.center,
                                child: k == 'del'
                                    ? Icon(
                                        Iconsax.back_square,
                                        color: t.textMuted,
                                        size: 22,
                                      )
                                    : Text(
                                        k,
                                        style: TextStyle(
                                          color: t.textPrimary,
                                          fontSize: 22,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showLimitsModal(TranzfaCard card, BankingService bankService) {
    final isUsd = _isDollarCard(card);
    final double maxDaily = isUsd ? 5000 : 2000000;
    final double maxMonthly = isUsd ? 15000 : 5000000;
    final double maxAtm = isUsd ? 1500 : 500000;
    final double maxWeb = isUsd ? 5000 : 1500000;

    double daily = card.dailyLimit.clamp(0, maxDaily);
    double monthly = card.monthlyLimit.clamp(0, maxMonthly);
    double atm = card.atmLimit.clamp(0, maxAtm);
    double web = card.webLimit.clamp(0, maxWeb);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final t = TranzfaTokens.of(ctx);
        return StatefulBuilder(
          builder: (ctx, setModal) {
            Widget sliderTile(
              String title,
              String hint,
              double value,
              double max,
              ValueChanged<double> onChanged,
            ) {
              return Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: t.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                hint,
                                style: TextStyle(
                                  color: t.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          _formatWholeCurrency(
                            value,
                            currency: card.fundingCurrency,
                          ),
                          style: TextStyle(
                            color: t.textAccent,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    SliderTheme(
                      data: SliderThemeData(
                        activeTrackColor: t.textAccent,
                        inactiveTrackColor: t.progressTrack,
                        thumbColor: t.textAccent,
                        overlayColor: t.textAccent.withValues(alpha: 0.14),
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 7,
                        ),
                      ),
                      child: Slider(
                        value: value,
                        min: 0,
                        max: max,
                        divisions: 20,
                        onChanged: (v) => setModal(() => onChanged(v)),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isUsd ? '\$0' : '₦0',
                          style: TextStyle(color: t.textMuted, fontSize: 10.5),
                        ),
                        Text(
                          _formatCompactAmount(
                            max,
                            currency: card.fundingCurrency,
                          ),
                          style: TextStyle(color: t.textMuted, fontSize: 10.5),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }

            return DraggableScrollableSheet(
              initialChildSize: 0.85,
              minChildSize: 0.6,
              maxChildSize: 0.95,
              builder: (_, sc) => Container(
                decoration: BoxDecoration(
                  color: t.card,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                  border: Border(top: BorderSide(color: t.textAccent, width: 2)),
                ),
                child: SingleChildScrollView(
                  controller: sc,
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 32),
                  child: Column(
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
                        'Configure ${card.brand} Limits',
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Granular spend caps reset at 12:00 AM WAT / 1st monthly',
                        style: TextStyle(color: t.textMuted, fontSize: 12),
                      ),
                      const SizedBox(height: 18),
                      sliderTile(
                        'Daily Spend Cap',
                        'Maximum combined card spend per 24 hours',
                        daily,
                        2000000,
                        (v) => daily = v,
                      ),
                      sliderTile(
                        'Monthly Billing Cap',
                        'Total cumulative spend allowed per month',
                        monthly,
                        5000000,
                        (v) => monthly = v,
                      ),
                      sliderTile(
                        'ATM Cash Withdrawal',
                        'Daily cash dispensing cap across terminals',
                        atm,
                        500000,
                        (v) => atm = v,
                      ),
                      sliderTile(
                        'Online & Web Checkout',
                        'Maximum per-day digital & recurring spend',
                        web,
                        1500000,
                        (v) => web = v,
                      ),
                      const SizedBox(height: 10),
                      TranzfaPrimaryButton(
                        label: 'Apply Spend Limits',
                        onPressed: () {
                          _applyCardLimits(
                            bankService,
                            card,
                            daily: daily,
                            monthly: monthly,
                            atm: atm,
                            web: web,
                          );
                          Navigator.pop(ctx);
                          _showSuccessSnack(
                            '${card.brand} spend limits updated.',
                          );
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
    );
  }

  void _showReplaceCardModal() {
    int selectedReason = -1;
    bool confirmed = false;

    const reasons = [
      ('Card Lost', 'Permanently deactivate and reissue card'),
      ('Card Stolen', 'Instant lock with expedited courier delivery'),
      ('Damaged Chip or Strip', 'Free replacement of worn physical card'),
      ('Suspicious Activity', 'Rotate PAN, CVV & virtual credentials'),
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final t = TranzfaTokens.of(ctx);
        return StatefulBuilder(
          builder: (ctx, setModal) {
            return Container(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 32),
              decoration: BoxDecoration(
                color: t.card,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border(top: BorderSide(color: t.crimson, width: 2)),
              ),
              child: confirmed
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Confirm Card Replacement',
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Your current card credentials will be rotated immediately and your new card dispatched to your registered address.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: t.textMuted, fontSize: 13),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: TranzfaSecondaryButton(
                                label: 'Back',
                                onPressed: () =>
                                    setModal(() => confirmed = false),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TranzfaPrimaryButton(
                                label: 'Replace Now',
                                backgroundColor: t.crimson,
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  _showSuccessSnack(
                                    'Replacement card queued for delivery.',
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Replace Card',
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Select a replacement reason',
                          style: TextStyle(color: t.textMuted, fontSize: 12.5),
                        ),
                        const SizedBox(height: 16),
                        ...List.generate(reasons.length, (i) {
                          final selected = selectedReason == i;
                          return GestureDetector(
                            onTap: () => setModal(() => selectedReason = i),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: selected
                                    ? t.crimson.withValues(alpha: 0.1)
                                    : t.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected ? t.crimson : t.border,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          reasons[i].$1,
                                          style: TextStyle(
                                            color: selected
                                                ? t.crimson
                                                : t.textPrimary,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        Text(
                                          reasons[i].$2,
                                          style: TextStyle(
                                            color: t.textMuted,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (selected)
                                    Icon(
                                      Icons.check_rounded,
                                      color: t.crimson,
                                      size: 18,
                                    ),
                                ],
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 8),
                        TranzfaPrimaryButton(
                          label: 'Continue',
                          backgroundColor:
                              selectedReason >= 0 ? t.crimson : null,
                          onPressed: selectedReason >= 0
                              ? () => setModal(() => confirmed = true)
                              : null,
                        ),
                      ],
                    ),
            );
          },
        );
      },
    );
  }

  void _showWalletModal({required bool isApple}) {
    final t = TranzfaTokens.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: t.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isApple ? Icons.apple : Iconsax.wallet_3,
              color: isApple ? t.textPrimary : t.textAccent,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              isApple ? 'Tokenized for Apple Pay' : 'Added to Google Pay',
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your card token is ready for encrypted contactless tap-to-pay checkout.',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 20),
            TranzfaPrimaryButton(
              label: 'Done',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  void _showSuccessSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: AppTheme.tranzfaBlue,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final deckCards = _resolveDeckCards(bankService);
    final safeIdx = deckCards.isEmpty
        ? 0
        : _selectedCardIndex.clamp(0, deckCards.length - 1);
    final activeCard = deckCards[safeIdx];

    return Scaffold(
      backgroundColor: t.bg,
      floatingActionButton: const TranzfaFloatingAiButton(),
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TranzfaBackHeader(
                  title: 'Card Vault',
                  padding: EdgeInsets.zero,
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
                  trailing: GestureDetector(
                    onTap: _showIssueCardModal,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: t.iconBadgeDecoration(radius: 11).gradient,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Iconsax.add, color: Colors.white, size: 15),
                          SizedBox(width: 4),
                          Text(
                            'New Card',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Filter Strip
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _filterChip(
                              t,
                              0,
                              'All Stacked (${deckCards.length})',
                            ),
                            const SizedBox(width: 8),
                            _filterChip(t, 1, 'Physical'),
                            const SizedBox(width: 8),
                            _filterChip(t, 2, 'Virtual'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Creative 1-2-3 Stacked Cards Deck
                TranzfaCardStack(
                  cards: deckCards,
                  activeIndex: safeIdx,
                  revealDetails: _showDetails,
                  onSelectCard: (idx) =>
                      setState(() => _selectedCardIndex = idx),
                  onCopyNumber: () => _copyCardPan(activeCard),
                ),
                const SizedBox(height: 16),

                // 4-Tile Command Dock
                _buildCommandDock(t, bankService, activeCard),
                if (activeCard.brand.toUpperCase() == 'VISA' ||
                    activeCard.isVirtual ||
                    _isDollarCard(activeCard)) ...[
                  const SizedBox(height: 16),
                  _buildDollarCardFundingPanel(t, bankService, activeCard),
                ],
                const SizedBox(height: 18),

                // Detailed Spend Limits & Velocity Console
                _buildSpendLimitsConsole(t, bankService, activeCard),
                const SizedBox(height: 16),

                // Live Security Score & Channel Controls
                _buildChannelSecurityCard(t, bankService, activeCard),
                const SizedBox(height: 16),

                // Wallet Provisioning & Card Actions
                _buildServicesList(t, bankService, activeCard),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _filterChip(TranzfaTokens t, int index, String label) {
    final selected = _filterIndex == index;
    return GestureDetector(
      onTap: () => setState(() {
        _filterIndex = index;
        _selectedCardIndex = 0;
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? t.textAccent : t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? t.textAccent : t.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Inter',
            color: selected
                ? (t.isDark ? AppTheme.darkBg : Colors.white)
                : t.textMuted,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildCommandDock(
    TranzfaTokens t,
    BankingService bankService,
    TranzfaCard card,
  ) {
    final items = [
      (
        _showDetails ? Iconsax.eye_slash : Iconsax.eye,
        _showDetails ? 'Mask' : 'Reveal',
        _showDetails,
        _toggleRevealDetails,
      ),
      (
        card.isFrozen ? Iconsax.unlock : Iconsax.lock_1,
        card.isFrozen ? 'Unfreeze' : 'Freeze',
        card.isFrozen,
        () => _toggleFreeze(bankService, card),
      ),
      (
        Iconsax.copy,
        'Copy PAN',
        false,
        () => _copyCardPan(card),
      ),
      (
        Iconsax.key,
        'Card PIN',
        false,
        _showResetPinModal,
      ),
    ];

    return Row(
      children: List.generate(items.length, (i) {
        final item = items[i];
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i == items.length - 1 ? 0 : 8),
            child: TranzfaSurfaceCard(
              highlighted: item.$3,
              isTile: true,
              radius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
              onTap: item.$4,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: t.iconBadgeDecoration(
                      radius: 11,
                      active: item.$3,
                    ),
                    child: Icon(
                      item.$1,
                      color: item.$3 ? Colors.white : t.iconColor,
                      size: 17,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: item.$3 ? Colors.white : t.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildDollarCardFundingPanel(
    TranzfaTokens t,
    BankingService bankService,
    TranzfaCard card,
  ) {
    final sources = ['USDC', 'USDT', 'USD', 'NGN'];
    final activeCurr = card.fundingCurrency.toUpperCase();
    final activeAcc =
        bankService.accounts.where((a) => a.code == activeCurr).firstOrNull;
    final activeBal = activeAcc?.balance ?? 0.0;
    final balPrefix = activeCurr == 'NGN' ? '₦' : '\$';
    final rewardsUsd = card.cashbackBalanceUsd > 0
        ? card.cashbackBalanceUsd
        : bankService.globalCashbackUsd;
    final pts = card.rewardPoints > 0
        ? card.rewardPoints
        : bankService.globalRewardPoints;

    return TranzfaSurfaceCard(
      key: const Key('cardsDollarFundingPanel'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: t.iconBadgeDecoration(radius: 11),
                child: Icon(Iconsax.wallet_3, color: t.iconColor, size: 17),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Global Dollar Card Funding',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Spend USD/USDC anywhere • Earn 2% USD cashback',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.textMuted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: t.jade.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: t.jade.withValues(alpha: 0.4)),
                ),
                child: Text(
                  '\$${rewardsUsd.toStringAsFixed(2)} • $pts pts',
                  maxLines: 1,
                  style: TextStyle(
                    color: t.jade,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: sources.map((code) {
              final selected = activeCurr == code;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: GestureDetector(
                    key: Key('cardFundingPill_$code'),
                    onTap: () {
                      if (_isPersistedCard(bankService, card)) {
                        bankService.updateCardFundingCurrency(card.id, code);
                      } else {
                        setState(() => _previewFundingCurrency = code);
                      }
                      _showSuccessSnack('Card now funded from $code wallet.');
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: selected ? t.textAccent : t.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected ? t.textAccent : t.border,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          code,
                          style: TextStyle(
                            color: selected
                                ? (t.isDark ? AppTheme.darkBg : Colors.white)
                                : t.textPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Available $activeCurr: $balPrefix${activeBal.toStringAsFixed(2)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.textMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                key: const Key('cardsGlobalSpendBtn'),
                onPressed: () =>
                    _showGlobalCardSpendModal(bankService, card, t),
                icon: const Icon(Iconsax.card_send, size: 15),
                label: const Text(
                  'Pay Online',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showGlobalCardSpendModal(
    BankingService bankService,
    TranzfaCard card,
    TranzfaTokens t,
  ) {
    final merchantCtrl = TextEditingController(text: 'ChatGPT Plus');
    final amountCtrl = TextEditingController(text: '20');
    final pinCtrl = TextEditingController();
    String selectedAsset = card.fundingCurrency.toUpperCase() == 'NGN'
        ? 'USDC'
        : card.fundingCurrency.toUpperCase();
    bool busy = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) => TranzfaModalDisposalScope(
        onDispose: () {
          merchantCtrl.dispose();
          amountCtrl.dispose();
          pinCtrl.dispose();
        },
        child: StatefulBuilder(
          builder: (ctx, setModal) => Container(
            padding: EdgeInsets.fromLTRB(
              20,
              18,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(top: BorderSide(color: t.border)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Authorize Dollar Card Spend',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Instant Visa authorization funded from your $selectedAsset wallet with 2% USD cashback.',
                    style: TextStyle(color: t.textMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: ['ChatGPT Plus', 'Netflix', 'AWS Cloud', 'Apple']
                        .map(
                          (m) => ActionChip(
                            label: Text(m, style: const TextStyle(fontSize: 11)),
                            onPressed: () =>
                                setModal(() => merchantCtrl.text = m),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: ['USDC', 'USDT', 'USD'].map((code) {
                      final active = selectedAsset == code;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(code),
                          selected: active,
                          onSelected: (_) =>
                              setModal(() => selectedAsset = code),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: merchantCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Merchant / Website Name',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: amountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Spend Amount (USD)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: pinCtrl,
                    obscureText: true,
                    maxLength: 4,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: '4-Digit Transaction PIN',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TranzfaPrimaryButton(
                    label: 'Authorize Global Visa Spend',
                    isLoading: busy,
                    onPressed: () async {
                      final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
                      if (merchantCtrl.text.trim().isEmpty || amt <= 0) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Enter merchant and positive amount.'),
                          ),
                        );
                        return;
                      }
                      final nav = Navigator.of(context);
                      final messenger = ScaffoldMessenger.of(context);
                      setModal(() => busy = true);
                      final res = await bankService.authorizeGlobalCardSpend(
                        merchantName: merchantCtrl.text.trim(),
                        amountUsd: amt,
                        fundingAsset: selectedAsset,
                        cardId: card.id,
                        pin: pinCtrl.text.trim(),
                      );
                      if (!mounted) return;
                      setModal(() => busy = false);
                      if (res['success'] == true) {
                        nav.pop();
                        final cashback =
                            (res['cashbackEarned'] as num?)?.toDouble() ??
                                (amt * 0.02);
                        nav.push(
                          MaterialPageRoute(
                            builder: (_) => TransactionReceiptScreen(
                              recipientName: merchantCtrl.text.trim(),
                              bankName:
                                  'Global Visa ($selectedAsset) • +\$${cashback.toStringAsFixed(2)} Cashback',
                              amount: amt,
                              currencySymbol: '\$',
                              transactionRef:
                                  res['reference']?.toString() ?? 'CRD-TXN',
                              dateTimeText:
                                  DateTime.now().toString().substring(0, 16),
                              transactionFee: '0.00 (2% Cashback)',
                            ),
                          ),
                        );
                      } else {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              res['message']?.toString() ??
                                  'Global Visa authorization failed.',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSpendLimitsConsole(
    TranzfaTokens t,
    BankingService bankService,
    TranzfaCard card,
  ) {
    final isUsd = _isDollarCard(card);
    final curr = card.fundingCurrency;
    final safeMonthly = card.monthlyLimit <= 0 ? 1.0 : card.monthlyLimit;
    final usedRatio = (card.currentSpent / safeMonthly).clamp(0.0, 1.0);
    final usedPercent = (usedRatio * 100).toStringAsFixed(1);
    final remaining = (card.monthlyLimit - card.currentSpent).clamp(
      0.0,
      card.monthlyLimit,
    );

    return TranzfaSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: t.iconBadgeDecoration(radius: 11),
                child: Icon(
                  Iconsax.speedometer,
                  color: t.iconColor,
                  size: 17,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Spend Limits & Velocity',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${card.brand} • Resets 12:00 AM daily',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                key: const Key('cardsEditLimitsBtn'),
                onTap: () => _showLimitsModal(card, bankService),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: t.textAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: t.textAccent.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    'Edit Caps',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textAccent,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Monthly Headroom Summary Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: t.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SPENT THIS CYCLE',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: t.textMuted,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _formatWholeCurrency(
                                card.currentSpent,
                                currency: curr,
                              ),
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'REMAINING HEADROOM',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: t.textMuted,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              _formatWholeCurrency(remaining, currency: curr),
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.jade,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TranzfaProgressBar(value: usedRatio.clamp(0.04, 1.0)),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '$usedPercent% of ${_formatCompactAmount(card.monthlyLimit, currency: curr)} used',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Monthly cycle',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2x2 Per-Channel Limit Matrix
          Row(
            children: [
              Expanded(
                child: _limitChannelTile(
                  t: t,
                  icon: Iconsax.calendar_1,
                  label: 'Daily Spend',
                  value: _formatCompactAmount(card.dailyLimit, currency: curr),
                  subLabel: '24h combined cap',
                  progress: (card.dailyLimit / (isUsd ? 5000 : 2000000))
                      .clamp(0.08, 1.0),
                  active: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _limitChannelTile(
                  t: t,
                  icon: Iconsax.chart_2,
                  label: 'Monthly Cap',
                  value: _formatCompactAmount(card.monthlyLimit, currency: curr),
                  subLabel: 'Rolling cycle ceiling',
                  progress: (card.monthlyLimit / (isUsd ? 15000 : 5000000))
                      .clamp(0.1, 1.0),
                  active: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _limitChannelTile(
                  t: t,
                  icon: Iconsax.money_recive,
                  label: 'ATM Withdrawal',
                  value: card.atmEnabled
                      ? _formatCompactAmount(card.atmLimit, currency: curr)
                      : 'Blocked',
                  subLabel: card.atmEnabled ? 'Daily cash limit' : 'Channel off',
                  progress: card.atmEnabled
                      ? (card.atmLimit / (isUsd ? 1500 : 500000))
                          .clamp(0.08, 1.0)
                      : 0.04,
                  active: card.atmEnabled,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _limitChannelTile(
                  t: t,
                  icon: Iconsax.global,
                  label: 'Online & Web',
                  value: card.webEnabled
                      ? _formatCompactAmount(card.webLimit, currency: curr)
                      : 'Blocked',
                  subLabel:
                      card.webEnabled ? 'Per-day e-commerce' : 'Channel off',
                  progress: card.webEnabled
                      ? (card.webLimit / (isUsd ? 5000 : 1500000))
                          .clamp(0.08, 1.0)
                      : 0.04,
                  active: card.webEnabled,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Quick One-Tap Limit Presets
          Text(
            'QUICK CAP PRESETS',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _presetButton(
                t: t,
                label: isUsd ? 'Starter \$500' : 'Starter ₦200K',
                selected: isUsd
                    ? card.dailyLimit <= 500
                    : card.dailyLimit == 200000,
                onTap: () {
                  final d = isUsd ? 500.0 : 200000.0;
                  final m = isUsd ? 1500.0 : 1000000.0;
                  final a = isUsd ? 0.0 : 50000.0;
                  final w = isUsd ? 500.0 : 150000.0;
                  _applyCardLimits(
                    bankService,
                    card,
                    daily: d,
                    monthly: m,
                    atm: a,
                    web: w,
                  );
                  _showSuccessSnack(
                    isUsd
                        ? 'Applied Starter cap preset (\$500/day)'
                        : 'Applied Starter cap preset (₦200K/day)',
                  );
                },
              ),
              const SizedBox(width: 8),
              _presetButton(
                t: t,
                label: isUsd ? 'Balanced \$1K' : 'Balanced ₦500K',
                selected: isUsd
                    ? card.dailyLimit == 1000
                    : card.dailyLimit == 500000,
                onTap: () {
                  final d = isUsd ? 1000.0 : 500000.0;
                  final m = isUsd ? 2500.0 : 2000000.0;
                  final a = isUsd ? 0.0 : 150000.0;
                  final w = isUsd ? 750.0 : 300000.0;
                  _applyCardLimits(
                    bankService,
                    card,
                    daily: d,
                    monthly: m,
                    atm: a,
                    web: w,
                  );
                  _showSuccessSnack(
                    isUsd
                        ? 'Applied Balanced cap preset (\$1K/day)'
                        : 'Applied Balanced cap preset (₦500K/day)',
                  );
                },
              ),
              const SizedBox(width: 8),
              _presetButton(
                t: t,
                label: isUsd ? 'Executive \$2.5K' : 'Executive ₦1M',
                selected: isUsd
                    ? card.dailyLimit >= 2500
                    : card.dailyLimit >= 1000000,
                onTap: () {
                  final d = isUsd ? 2500.0 : 1000000.0;
                  final m = isUsd ? 10000.0 : 3500000.0;
                  final a = isUsd ? 0.0 : 250000.0;
                  final w = isUsd ? 2000.0 : 800000.0;
                  _applyCardLimits(
                    bankService,
                    card,
                    daily: d,
                    monthly: m,
                    atm: a,
                    web: w,
                  );
                  _showSuccessSnack(
                    isUsd
                        ? 'Applied Executive cap preset (\$2.5K/day)'
                        : 'Applied Executive cap preset (₦1M/day)',
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _limitChannelTile({
    required TranzfaTokens t,
    required IconData icon,
    required String label,
    required String value,
    required String subLabel,
    required double progress,
    required bool active,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: active ? t.textAccent : t.textMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              color: active ? t.textPrimary : t.textMuted,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textMuted,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 8),
          TranzfaProgressBar(value: progress),
        ],
      ),
    );
  }

  Widget _presetButton({
    required TranzfaTokens t,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? t.textAccent.withValues(alpha: 0.14) : t.surface,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: selected ? t.textAccent : t.border),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: selected ? t.textAccent : t.textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChannelSecurityCard(
    TranzfaTokens t,
    BankingService bankService,
    TranzfaCard card,
  ) {
    final score = _computeSecurityScore(card);
    final label = score >= 80
        ? 'Excellent Protection'
        : (score >= 60 ? 'Good Protection' : 'Standard Protection');

    return TranzfaSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: t.iconBadgeDecoration(radius: 11),
                child: Icon(
                  Iconsax.shield_tick,
                  color: t.iconColor,
                  size: 17,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Security & Channel Controls',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '$score / 100',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.jade,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TranzfaProgressBar(value: score / 100),
          const SizedBox(height: 14),
          _channelSwitchTile(
            t: t,
            title: 'Online & Web Checkout',
            subtitle: 'Authorize digital e-commerce and subscriptions',
            value: card.webEnabled,
            onChanged: (v) =>
                _applyCardChannelToggle(bankService, card, webEnabled: v),
          ),
          _channelSwitchTile(
            t: t,
            title: 'ATM Cash Withdrawals',
            subtitle: 'Allow cash withdrawals at bank ATMs',
            value: card.atmEnabled,
            onChanged: (v) =>
                _applyCardChannelToggle(bankService, card, atmEnabled: v),
          ),
          _channelSwitchTile(
            t: t,
            title: 'POS & Contactless Tap',
            subtitle: 'Allow merchant terminals and NFC tap-to-pay',
            value: card.posEnabled && _contactlessEnabled,
            onChanged: (v) {
              setState(() => _contactlessEnabled = v);
              _applyCardChannelToggle(bankService, card, posEnabled: v);
            },
          ),
          _channelSwitchTile(
            t: t,
            title: 'International FX Spend',
            subtitle: 'Allow USD, EUR & GBP online settlements',
            value: card.internationalEnabled,
            onChanged: (v) => _applyCardChannelToggle(
              bankService,
              card,
              internationalEnabled: v,
            ),
          ),
          _channelSwitchTile(
            t: t,
            title: 'Biometric & 2FA Verification',
            subtitle: 'Require biometric or OTP approval above ₦50,000',
            value: _biometricEnabled && _twoFAEnabled,
            onChanged: (v) => setState(() {
              _biometricEnabled = v;
              _twoFAEnabled = v;
            }),
          ),
        ],
      ),
    );
  }

  Widget _channelSwitchTile({
    required TranzfaTokens t,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch.adaptive(
            value: value,
            activeThumbColor: Colors.white,
            activeTrackColor: AppTheme.tranzfaBlue,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildServicesList(
    TranzfaTokens t,
    BankingService bankService,
    TranzfaCard activeCard,
  ) {
    final rows = <(IconData, String, String, VoidCallback)>[
      (
        Iconsax.wallet_3,
        'Apple Pay / Google Pay',
        'Tokenize card for mobile tap checkout',
        () => _showWalletModal(isApple: true),
      ),
      if (!activeCard.isActivated)
        (
          Iconsax.tick_circle,
          'Activate Delivered Card',
          'Unlock your physical card with 4-digit PIN',
          () {
            bankService.activateCard(activeCard.id);
            _showSuccessSnack('${activeCard.brand} card activated cleanly.');
          },
        ),
      (
        Iconsax.refresh,
        'Replace Card',
        'Block lost/damaged card and reissue',
        _showReplaceCardModal,
      ),
      (
        Iconsax.card_add,
        'Issue Additional Card',
        'Add another Verve, Mastercard or Visa card',
        _showIssueCardModal,
      ),
      (
        Iconsax.danger,
        'Report Unauthorised Charge',
        'Lock card immediately and flag transaction',
        () => _showSuccessSnack(
          'Fraud alert ticket raised for ${activeCard.brand}.',
        ),
      ),
    ];

    return TranzfaSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Card Services & Wallets',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          ...List.generate(rows.length, (i) {
            final row = rows[i];
            return Column(
              children: [
                InkWell(
                  onTap: row.$4,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: t.iconBadgeDecoration(radius: 10),
                          child: Icon(row.$1, color: t.iconColor, size: 16),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                row.$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                row.$3,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textMuted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: t.textMuted,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),
                if (i < rows.length - 1)
                  Divider(color: t.border, height: 1),
              ],
            );
          }),
        ],
      ),
    );
  }
}
