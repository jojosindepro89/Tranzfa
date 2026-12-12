import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../models/BankingModels.dart';
import '../services/ApiService.dart';
import '../services/BankingService.dart';
import '../services/CoreBankingService.dart';
import '../services/SecurityService.dart';
import '../theme/AppTheme.dart';
import '../widgets/TranzfaUi.dart';
import 'DashboardScreen.dart';
import 'ProfileScreen.dart';
import 'SelfServiceScreens.dart';
import 'TransactionReceiptScreen.dart';
import 'TranzfaGlobalScreen.dart';

class SendMoneyScreen extends StatefulWidget {
  final String currencyCode;
  final int initialTab;
  final bool asNavTab;

  const SendMoneyScreen({
    super.key,
    this.currencyCode = 'NGN',
    this.initialTab = 0,
    this.asNavTab = false,
  });

  @override
  State<SendMoneyScreen> createState() => _SendMoneyScreenState();
}

class _SendMoneyScreenState extends State<SendMoneyScreen> {
  // Active Naira routes ONLY:
  // 1: Tranzfa to Tranzfa, 2: Other Banks, 4: Multiple Beneficiaries
  late bool _showHub;
  late int _transferTab;
  final TextEditingController _amountController = TextEditingController();
  final FocusNode _amountFocusNode = FocusNode();
  int _selectedBeneficiaryIndex = -1;
  bool _saveAsBeneficiary = false;
  bool _otherBankUseBeneficiary = false;

  final String _sourceAccountId = 'accNgnSavings';

  // Same-bank & Other Banks fields
  final TextEditingController _accountNumberController =
      TextEditingController(text: '0123456789');
  final TextEditingController _recipientNameController =
      TextEditingController(text: 'Oluwaseun Adeyemi');
  final TextEditingController _narrationController = TextEditingController();
  late String _selectedBankCode;
  late String _selectedBankName;

  // Multiple beneficiaries list
  final List<Map<String, String>> _bulkEntries = [
    {'name': 'Oluwaseun Adeyemi', 'account': '0123456789', 'bank': 'GTBank', 'amount': '15000'},
    {'name': 'Chidi Obi', 'account': '2004914412', 'bank': 'Zenith Bank PLC', 'amount': '10000'},
  ];

  @override
  void initState() {
    super.initState();
    final banks = CoreBankingService.getCommercialBanks();
    _selectedBankCode = banks.first.code;
    _selectedBankName = banks.first.name;
    if (widget.initialTab == 1 || widget.initialTab == 2 || widget.initialTab == 4) {
      _transferTab = widget.initialTab;
      _showHub = false;
    } else {
      _transferTab = 2;
      _showHub = true;
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _amountFocusNode.dispose();
    _accountNumberController.dispose();
    _recipientNameController.dispose();
    _narrationController.dispose();
    super.dispose();
  }

  String _formatAmount(String digits) {
    if (digits.isEmpty) return '0';
    final doubleVal = double.tryParse(digits) ?? 0;
    final parts =
        doubleVal.toStringAsFixed(digits.contains('.') ? 2 : 0).split('.');
    final integerPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    return parts.length > 1 ? '$integerPart.${parts[1]}' : integerPart;
  }

  RailType _railForTab(int tab) {
    switch (tab) {
      case 1:
        return RailType.intraBank;
      case 4:
        return RailType.bulkTransfer;
      default:
        return RailType.interbankNip;
    }
  }

  Future<void> _handleTransfer() async {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context, listen: false);
    final double amount = _transferTab == 4
        ? _bulkEntries.fold(
            0.0,
            (s, e) => s + (double.tryParse(e['amount'] ?? '0') ?? 0),
          )
        : (double.tryParse(_amountController.text.replaceAll(',', '').trim()) ?? 0);

    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount to transfer.')),
      );
      return;
    }

    final String recipientName = switch (_transferTab) {
      1 => _recipientNameController.text.trim().isNotEmpty
          ? _recipientNameController.text.trim()
          : 'Same-Bank Recipient',
      2 => _recipientNameController.text.trim().isNotEmpty
          ? _recipientNameController.text.trim()
          : 'Bank Recipient',
      _ => '${_bulkEntries.length} Beneficiaries (Bulk)',
    };

    final String destAccountNum = switch (_transferTab) {
      4 => '${_bulkEntries.length} accounts',
      _ => _accountNumberController.text.trim(),
    };

    final String destBankName = switch (_transferTab) {
      1 => 'Tranzfa Bank (Intra-Bank)',
      2 => _selectedBankName,
      _ => 'Multiple Nigerian Banks',
    };

    final String destBankCode = switch (_transferTab) {
      1 => '082',
      2 => _selectedBankCode,
      _ => 'BLK',
    };

    bool isProcessing = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        return TranzfaTextControllerScope(
          initialText: '',
          builder: (_, pinController) {
            return StatefulBuilder(
              builder: (sheetContext, setModalState) {
                return Container(
                  padding: EdgeInsets.only(
                    top: 20,
                    left: 24,
                    right: 24,
                    bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 24,
                  ),
                  decoration: BoxDecoration(
                    color: t.card,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(28)),
                    border: Border(top: BorderSide(color: t.border)),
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
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: t.tileDecoration(radius: 14),
                            child: Center(
                              child:
                                  TranzfaSvgIcon('lock', size: 20, color: t.jade),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Authorize transfer',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    color: t.textPrimary,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Sending ₦${_formatAmount(amount.toStringAsFixed(0))} to $recipientName',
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
                      const SizedBox(height: 18),
                      TextField(
                        controller: pinController,
                        keyboardType: TextInputType.number,
                        obscureText: true,
                        maxLength: 4,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontSize: 24,
                          letterSpacing: 12,
                          fontWeight: FontWeight.w700,
                        ),
                        decoration: InputDecoration(
                          counterText: '',
                          filled: true,
                          fillColor: t.surface,
                          hintText: '••••',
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
                      const SizedBox(height: 20),
                      TranzfaPrimaryButton(
                        label: 'Confirm transfer',
                        isLoading: isProcessing,
                        onPressed: () async {
                          if (isProcessing) return;
                          final enteredPin = pinController.text.trim();
                          final liveSession = !bankService.isDemoSession &&
                              ApiService.hasLiveSession;
                          if (liveSession
                              ? !SecurityService.isValidPinFormat(enteredPin)
                              : !bankService.verifyTransactionPin(enteredPin)) {
                            final msg = !liveSession &&
                                    bankService.pinRateLimiter.isLocked
                                ? 'PIN temporarily locked. Try again in ${bankService.pinRateLimiter.remainingCooldown().inSeconds}s.'
                                : (liveSession
                                    ? 'Enter your 4-digit transaction PIN.'
                                    : 'Incorrect transaction PIN.');
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(msg)),
                            );
                            return;
                          }
                          setModalState(() => isProcessing = true);

                          final res = await bankService.executeTranzfaTransfer(
                            rail: _railForTab(_transferTab),
                            accountNumber: destAccountNum,
                            bankCode: destBankCode,
                            bankName: destBankName,
                            recipientName: recipientName,
                            amount: amount,
                            sourceAccountId: _sourceAccountId,
                            narration: _narrationController.text.trim(),
                            transactionPin: enteredPin,
                          );

                          if (_saveAsBeneficiary &&
                              (_transferTab == 1 || _transferTab == 2)) {
                            bankService.addBeneficiary(
                              BeneficiaryItem(
                                id: 'ben_${DateTime.now().microsecondsSinceEpoch}',
                                name: recipientName,
                                accountNumber: destAccountNum,
                                bankCode: destBankCode,
                                bankName: destBankName,
                                isIntraBank: _transferTab == 1,
                              ),
                            );
                          }

                          if (!mounted) return;
                          Navigator.pop(modalContext);

                          final normalizedStatus = res.status.toUpperCase();
                          final isPending = {
                            'PENDING',
                            'PROCESSING',
                            'ACCEPTED',
                            'HELD_FOR_REVIEW',
                            'PENDING_VERIFICATION',
                            'UNKNOWN',
                          }.contains(normalizedStatus);

                          if (isPending) {
                            _showPendingVerificationModal(
                              context: context,
                              res: res,
                              amount: amount,
                              recipientName: recipientName,
                              bankName: destBankName,
                            );
                          } else if (!res.success) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(res.message)),
                            );
                          } else {
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (_) => TransactionReceiptScreen(
                                  transactionRef: res.reference,
                                  amount: amount,
                                  recipientName: recipientName,
                                  bankName: destBankName,
                                  dateTimeText: DateTime.now()
                                      .toString()
                                      .substring(0, 16),
                                  transactionFee:
                                      '₦${_formatAmount(res.fee.toStringAsFixed(2))}',
                                  statusText: normalizedStatus,
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  void _showPendingVerificationModal({
    required BuildContext context,
    required TransferExecutionResult res,
    required double amount,
    required String recipientName,
    required String bankName,
  }) {
    final t = TranzfaTokens.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: t.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: t.amber.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(
                child: TranzfaSvgIcon('lock', size: 20, color: t.amber),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              res.status.toUpperCase() == 'UNKNOWN'
                  ? 'Transfer status unconfirmed'
                  : 'Transfer pending',
              style: TextStyle(
                fontFamily: 'Inter',
                color: t.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              res.status.toUpperCase() == 'UNKNOWN'
                  ? 'The banking service did not confirm the outcome yet. Check transaction history before retrying.'
                  : res.message,
              style: TextStyle(
                fontFamily: 'Inter',
                color: t.textMuted,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Recipient: $recipientName • $bankName',
              style: TextStyle(
                fontFamily: 'Inter',
                color: t.textPrimary,
                fontSize: 13,
              ),
            ),
            Text(
              'Amount: ₦${_formatAmount(amount.toStringAsFixed(2))}',
              style: TextStyle(
                fontFamily: 'Inter',
                color: t.textPrimary,
                fontSize: 13,
              ),
            ),
            if (res.reference.isNotEmpty)
              Text(
                'Reference: ${res.reference}',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textMuted,
                  fontSize: 12.5,
                ),
              ),
            const SizedBox(height: 20),
            TranzfaSecondaryButton(
              label: 'Close',
              onPressed: () => Navigator.pop(sheetContext),
            ),
          ],
        ),
      ),
    );
  }

  String _titleForMode() {
    if (_showHub) return 'Transfer';
    return switch (_transferTab) {
      1 => 'Tranzfa to Tranzfa',
      2 => 'Other Banks',
      _ => 'Multiple beneficiaries',
    };
  }

  void _handleBottomNav(int index) {
    switch (index) {
      case 0:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const DashboardScreen()),
        );
        break;
      case 1:
        if (!_showHub) setState(() => _showHub = true);
        break;
      case 2:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => const TranzfaGlobalScreen(asNavTab: true),
          ),
        );
        break;
      case 3:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const ProfileScreen()),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final activeAcc = bankService.accounts.firstWhere(
      (a) => a.id == _sourceAccountId,
      orElse: () => bankService.activeAccount,
    );

    return Scaffold(
      backgroundColor: t.bg,
      extendBody: widget.asNavTab,
      floatingActionButton:
          widget.asNavTab ? const TranzfaFloatingAiButton() : null,
      bottomNavigationBar: widget.asNavTab
          ? TranzfaHomeNavBar(currentIndex: 1, onSelect: _handleBottomNav)
          : null,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          bottom: !widget.asNavTab,
          child: Column(
            children: [
              TranzfaBackHeader(
                title: _titleForMode(),
                onBack: () {
                  if (!_showHub && widget.initialTab == 0) {
                    setState(() => _showHub = true);
                  } else if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) => const DashboardScreen(),
                      ),
                    );
                  }
                },
                trailing: IconButton(
                  tooltip: 'Saved beneficiaries',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const BeneficiariesScreen(),
                    ),
                  ),
                  icon: TranzfaSvgIcon('user', size: 19, color: t.textAccent),
                ),
              ),
              if (_showHub)
                Expanded(child: _buildRouteHub(t, bankService))
              else
                Expanded(child: _buildTransferFlow(t, bankService, activeAcc)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRouteHub(TranzfaTokens t, BankingService bankService) {
    final routes = [
      (1, 'bank', 'Tranzfa to Tranzfa', 'Instant same-bank transfer with zero charge', 'Free'),
      (2, 'send', 'Other Banks', 'Instant transfer to any Nigerian commercial bank', 'Instant'),
      (4, 'grid', 'Multiple Beneficiaries', 'Pay 2 or more recipients in a single batch', 'Bulk'),
    ];

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        10,
        20,
        widget.asNavTab ? 108 : 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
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
                Icon(Icons.bolt_rounded, size: 16, color: t.iconColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '₦0 Tranzfa transfers • ${bankService.activeKycTierInfo.badgeText} active',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Where is this\ngoing?',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textPrimary,
              fontSize: 28,
              height: 1.12,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.7,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Choose any transfer channel below.',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textMuted,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 18),
          ...routes.map((r) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _buildRouteCard(
                  t: t,
                  iconName: r.$2,
                  title: r.$3,
                  subtitle: r.$4,
                  badge: r.$5,
                  onTap: () => setState(() {
                    _transferTab = r.$1;
                    _showHub = false;
                  }),
                ),
              )),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TranzfaSecondaryButton(
                  label: 'Beneficiaries',
                  height: 44,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const BeneficiariesScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TranzfaSecondaryButton(
                  label: 'Standing Orders',
                  height: 44,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const StandingInstructionsScreen(),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            'SAVED BENEFICIARIES',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          ...List.generate(bankService.beneficiaries.length, (i) {
            final b = bankService.beneficiaries[i];
            final selected = _selectedBeneficiaryIndex == i;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedBeneficiaryIndex = i;
                    _transferTab = b.isIntraBank ? 1 : 2;
                    _selectedBankCode = b.bankCode;
                    _selectedBankName = b.bankName;
                    _accountNumberController.text = b.accountNumber;
                    _recipientNameController.text = b.name;
                    _showHub = false;
                  });
                },
                child: TranzfaSurfaceCard(
                  highlighted: selected,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  radius: 16,
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: t.tileDecoration(radius: 14),
                        alignment: Alignment.center,
                        child: Text(
                          b.name[0].toUpperCase(),
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: selected ? Colors.white : t.textAccent,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b.name,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: selected ? Colors.white : t.textPrimary,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${b.bankName} • ${b.accountNumber}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: selected
                                    ? Colors.white.withValues(alpha: 0.78)
                                    : t.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TranzfaSvgIcon(
                        'chevron',
                        size: 16,
                        color: selected ? Colors.white : t.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildRouteCard({
    required TranzfaTokens t,
    required String iconName,
    required String title,
    required String subtitle,
    required String badge,
    required VoidCallback onTap,
  }) {
    return TranzfaSurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: t.iconBadgeDecoration(radius: 14),
            child: Center(
              child: TranzfaSvgIcon(iconName, size: 19, color: t.iconColor),
            ),
          ),
          const SizedBox(width: 12),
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
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: t.jade.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              badge,
              style: TextStyle(
                fontFamily: 'Inter',
                color: t.textAccent,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 6),
          TranzfaSvgIcon('chevron', size: 15, color: t.textMuted),
        ],
      ),
    );
  }

  Widget _buildTransferFlow(
    TranzfaTokens t,
    BankingService bankService,
    CurrencyAccount activeAcc,
  ) {
    final totalBulk = _bulkEntries.fold(
      0.0,
      (s, e) => s + (double.tryParse(e['amount'] ?? '0') ?? 0),
    );

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_transferTab == 1) _buildSameBankFields(t),
                if (_transferTab == 2) _buildOtherBankFields(t),
                if (_transferTab == 4) _buildBulkFields(t),
                const SizedBox(height: 14),
                TranzfaSurfaceCard(
                  padding: const EdgeInsets.all(14),
                  child: TextField(
                    controller: _narrationController,
                    style: TextStyle(color: t.textPrimary, fontSize: 13.5),
                    decoration: const InputDecoration(
                      labelText: 'Narration / Remark (Optional)',
                      isDense: true,
                    ),
                  ),
                ),
                if (_transferTab != 4) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Amount',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TranzfaSurfaceCard(
                    onTap: () => _amountFocusNode.requestFocus(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '₦ ',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.jade,
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Expanded(
                              child: TextField(
                                key: const Key('transferAmountField'),
                                controller: _amountController,
                                focusNode: _amountFocusNode,
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                textInputAction: TextInputAction.done,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'^\d*\.?\d{0,2}'),
                                  ),
                                ],
                                onChanged: (_) => setState(() {}),
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textPrimary,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.8,
                                ),
                                decoration: InputDecoration(
                                  hintText: '0.00',
                                  hintStyle: TextStyle(
                                    fontFamily: 'Inter',
                                    color: t.textMuted.withValues(alpha: 0.45),
                                    fontSize: 32,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.8,
                                  ),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                            Flexible(
                              child: Text(
                                _transferTab == 2 ? 'Fee ~₦10.75' : 'Fee Free',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.jade,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'From ${activeAcc.name} (${activeAcc.accountNumber}): ₦${_formatAmount(activeAcc.balance.toStringAsFixed(0))}',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: t.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: ['5000', '10000', '25000', '50000'].map((amt) {
                      final selected =
                          _amountController.text.replaceAll(',', '').trim() == amt;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: TranzfaSurfaceCard(
                            highlighted: selected,
                            radius: 12,
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            onTap: () => setState(() {
                              _amountController.value = TextEditingValue(
                                text: amt,
                                selection: TextSelection.collapsed(
                                  offset: amt.length,
                                ),
                              );
                            }),
                            child: Center(
                              child: Text(
                                '₦${int.parse(amt) ~/ 1000}k',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: selected ? Colors.white : t.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ] else ...[
                  const SizedBox(height: 14),
                  TranzfaSurfaceCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Batch Total (${_bulkEntries.length} recipients)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: t.textMuted, fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '₦${_formatAmount(totalBulk.toStringAsFixed(0))}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            8,
            20,
            widget.asNavTab ? 94 : 16,
          ),
          child: TranzfaPrimaryButton(
            label: 'Review transfer',
            onPressed: _handleTransfer,
          ),
        ),
      ],
    );
  }

  Widget _buildSameBankFields(TranzfaTokens t) {
    return TranzfaSurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tranzfa 10-digit Account Number',
            style: TextStyle(color: t.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _accountNumberController,
            keyboardType: TextInputType.number,
            maxLength: 10,
            decoration: const InputDecoration(
              counterText: '',
              hintText: '2071849302',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Recipient Account Name',
            style: TextStyle(color: t.textMuted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _recipientNameController,
            decoration: const InputDecoration(hintText: 'Recipient full name'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _saveAsBeneficiary,
            activeColor: t.textAccent,
            onChanged: (v) => setState(() => _saveAsBeneficiary = v),
            title: Text(
              'Save to beneficiaries',
              style: TextStyle(color: t.textPrimary, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  void _showBankPickerSheet(
    TranzfaTokens t,
    List<BankInfo> banks,
  ) {
    String query = '';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            final filtered = banks
                .where(
                  (b) => b.name.toLowerCase().contains(query.toLowerCase()),
                )
                .toList();
            return DraggableScrollableSheet(
              initialChildSize: 0.72,
              minChildSize: 0.45,
              maxChildSize: 0.92,
              builder: (_, sc) => Container(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                decoration: BoxDecoration(
                  color: t.card,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(26),
                  ),
                  border: Border(top: BorderSide(color: t.border)),
                ),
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
                    const SizedBox(height: 16),
                    Text(
                      'Select Destination Bank',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      onChanged: (v) => setModal(() => query = v),
                      style: TextStyle(color: t.textPrimary, fontSize: 13.5),
                      decoration: InputDecoration(
                        prefixIcon: Icon(
                          Iconsax.search_normal,
                          size: 18,
                          color: t.textMuted,
                        ),
                        hintText: 'Search bank name',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.separated(
                        controller: sc,
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => Divider(
                          color: t.border,
                          height: 1,
                        ),
                        itemBuilder: (_, idx) {
                          final b = filtered[idx];
                          final active = b.code == _selectedBankCode;
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            leading: Container(
                              width: 38,
                              height: 38,
                              decoration: t.iconBadgeDecoration(
                                radius: 12,
                                active: active,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                b.name.isNotEmpty
                                    ? b.name[0].toUpperCase()
                                    : 'B',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: active ? Colors.white : t.iconColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            title: Text(
                              b.name,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textPrimary,
                                fontSize: 14,
                                fontWeight:
                                    active ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                            trailing: active
                                ? Icon(
                                    Icons.check_circle_rounded,
                                    color: t.textAccent,
                                    size: 19,
                                  )
                                : null,
                            onTap: () {
                              setState(() {
                                _selectedBankName = b.name;
                                _selectedBankCode = b.code;
                              });
                              Navigator.pop(ctx);
                            },
                          );
                        },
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

  void _selectBeneficiary(BeneficiaryItem b) {
    setState(() {
      _selectedBankName = b.bankName;
      _selectedBankCode = b.bankCode;
      _accountNumberController.text = b.accountNumber;
      _recipientNameController.text = b.name;
    });
  }

  Widget _buildOtherBankFields(TranzfaTokens t) {
    final banks = CoreBankingService.getCommercialBanks();
    final beneficiaries =
        Provider.of<BankingService>(context, listen: false).beneficiaries;
    final hasVerifiedName = _accountNumberController.text.trim().length == 10 &&
        _recipientNameController.text.trim().isNotEmpty;
    final cleanAcct = _accountNumberController.text.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Classy Mode Toggle: New Transfer (Save as Beneficiary) vs Make Transfer to Beneficiary
        TranzfaSurfaceCard(
          padding: const EdgeInsets.all(6),
          radius: 16,
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  key: const Key('otherBanksNewRecipientBtn'),
                  onTap: () => setState(() => _otherBankUseBeneficiary = false),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      gradient: !_otherBankUseBeneficiary
                          ? AppTheme.brandButtonGradient
                          : null,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        'New Transfer',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: !_otherBankUseBeneficiary
                              ? Colors.white
                              : t.textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: GestureDetector(
                  key: const Key('otherBanksMakeBeneficiaryTransferBtn'),
                  onTap: () {
                    setState(() {
                      _otherBankUseBeneficiary = true;
                      if (beneficiaries.isNotEmpty) {
                        final alreadyMatched = beneficiaries.any(
                          (b) => b.accountNumber == cleanAcct,
                        );
                        if (!alreadyMatched) {
                          _selectBeneficiary(beneficiaries.first);
                        }
                      }
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      gradient: _otherBankUseBeneficiary
                          ? AppTheme.brandButtonGradient
                          : null,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Make Transfer to Beneficiary',
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _otherBankUseBeneficiary
                                ? Colors.white
                                : t.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Saved Beneficiaries Strip (Always visible inside Other Banks)
        if (beneficiaries.isNotEmpty) ...[
          TranzfaSurfaceCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: t.iconBadgeDecoration(radius: 9),
                      child: Icon(
                        Iconsax.people,
                        color: t.iconColor,
                        size: 14,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _otherBankUseBeneficiary
                            ? 'Select Beneficiary to Pay'
                            : 'Saved Beneficiaries (${beneficiaries.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const BeneficiariesScreen(),
                        ),
                      ),
                      child: Text(
                        'Manage',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_otherBankUseBeneficiary)
                  Column(
                    children: List.generate(beneficiaries.length, (idx) {
                      final b = beneficiaries[idx];
                      final selected = cleanAcct == b.accountNumber;
                      return Padding(
                        padding: EdgeInsets.only(
                          bottom: idx == beneficiaries.length - 1 ? 0 : 8,
                        ),
                        child: GestureDetector(
                          key: Key('otherBanksBeneficiaryCard_$idx'),
                          onTap: () => _selectBeneficiary(b),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? t.textAccent.withValues(alpha: 0.12)
                                  : t.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected ? t.textAccent : t.border,
                                width: selected ? 1.3 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: t.iconBadgeDecoration(
                                    radius: 12,
                                    active: selected,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    b.name.isNotEmpty
                                        ? b.name[0].toUpperCase()
                                        : 'B',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: selected ? Colors.white : t.iconColor,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        b.name,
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
                                        '${b.bankName} • ${b.accountNumber}',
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
                                if (selected)
                                  Icon(
                                    Icons.check_circle_rounded,
                                    color: t.textAccent,
                                    size: 19,
                                  )
                                else
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: t.textMuted,
                                    size: 18,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  )
                else
                  SizedBox(
                    height: 54,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: beneficiaries.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final b = beneficiaries[idx];
                        final selected = cleanAcct == b.accountNumber;
                        return GestureDetector(
                          onTap: () => _selectBeneficiary(b),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? t.textAccent.withValues(alpha: 0.14)
                                  : t.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected ? t.sapphireLink : t.border,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: t.iconBadgeDecoration(
                                    radius: 9,
                                    active: selected,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    b.name.isNotEmpty
                                        ? b.name[0].toUpperCase()
                                        : 'B',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: selected ? Colors.white : t.iconColor,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      b.name.split(' ').first,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: selected
                                            ? t.textAccent
                                            : t.textPrimary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      b.bankName.split(' ').first,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: t.textMuted,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Classy Destination Recipient Card (New Transfer & Selected Summary)
        if (!_otherBankUseBeneficiary)
          TranzfaSurfaceCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DESTINATION BANK',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                  ),
                ),
                const SizedBox(height: 8),
                GestureDetector(
                  key: const Key('otherBanksSelectBankBtn'),
                  onTap: () => _showBankPickerSheet(t, banks),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: t.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: t.iconBadgeDecoration(radius: 10),
                          child: Icon(
                            Iconsax.bank,
                            color: t.iconColor,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Text(
                            _selectedBankName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: t.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: t.textAccent,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'ACCOUNT NUMBER',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '${cleanAcct.length}/10 digits',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: cleanAcct.length == 10 ? t.jade : t.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _accountNumberController,
                  keyboardType: TextInputType.number,
                  maxLength: 10,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.0,
                  ),
                  decoration: const InputDecoration(
                    counterText: '',
                    hintText: '0123456789',
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'RECIPIENT NAME',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ),
                    if (hasVerifiedName) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: t.jade.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.verified_rounded,
                                size: 13,
                                color: t.jade,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  'Account Verified',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    color: t.jade,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _recipientNameController,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Recipient full name',
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _saveAsBeneficiary
                        ? t.textAccent.withValues(alpha: 0.1)
                        : t.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _saveAsBeneficiary ? t.textAccent : t.border,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: t.iconBadgeDecoration(
                          radius: 10,
                          active: _saveAsBeneficiary,
                        ),
                        child: Icon(
                          _saveAsBeneficiary
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_add_outlined,
                          color: _saveAsBeneficiary ? Colors.white : t.iconColor,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Save as Beneficiary',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Keep for one-tap future transfers',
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
                      Switch.adaptive(
                        key: const Key('otherBanksSaveBeneficiaryToggle'),
                        value: _saveAsBeneficiary,
                        activeThumbColor: Colors.white,
                        activeTrackColor: AppTheme.tranzfaBlue,
                        onChanged: (v) =>
                            setState(() => _saveAsBeneficiary = v),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          TranzfaSurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: t.iconBadgeDecoration(radius: 12, active: true),
                  child: const Icon(
                    Iconsax.tick_circle,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sending to ${_recipientNameController.text.isEmpty ? 'Beneficiary' : _recipientNameController.text}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '$_selectedBankName • ${cleanAcct.isEmpty ? 'Select beneficiary above' : cleanAcct}',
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
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildBulkFields(TranzfaTokens t) {
    return TranzfaSurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'MULTIPLE BENEFICIARIES QUEUE',
            style: TextStyle(
              color: t.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 10),
          ...List.generate(_bulkEntries.length, (i) {
            final e = _bulkEntries[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: t.tileDecoration(radius: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e['name']!,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${e['bank']} • ${e['account']}',
                            style: TextStyle(color: t.textMuted, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '₦${_formatAmount(e['amount']!)}',
                      style: TextStyle(
                        color: t.textAccent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
