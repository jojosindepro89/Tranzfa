import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/ApiService.dart';
import '../services/BankingService.dart';
import '../services/CoreBankingService.dart';
import '../theme/AppTheme.dart';
import '../widgets/FxSwapModal.dart';
import '../widgets/TranzfaAccountDetailsModal.dart';
import '../widgets/TranzfaUi.dart';
import 'CardsScreen.dart';
import 'DashboardScreen.dart';
import 'ProfileScreen.dart';
import 'SendMoneyScreen.dart';
import 'TransactionReceiptScreen.dart';

class TranzfaGlobalScreen extends StatefulWidget {
  final bool asNavTab;

  const TranzfaGlobalScreen({super.key, this.asNavTab = false});

  @override
  State<TranzfaGlobalScreen> createState() => _TranzfaGlobalScreenState();
}

class _TranzfaGlobalScreenState extends State<TranzfaGlobalScreen> {
  // 0: Overview (KAST Dollar Hub), 1: Stablecoins & Chains, 2: Bank Accounts
  int _segmentIndex = 0;

  // Global Wire form controllers
  final TextEditingController _recipientCtrl = TextEditingController();
  final TextEditingController _ibanOrRoutingCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController(text: '100');
  String _sendCurrency = 'USD';
  bool _sending = false;

  // Inline Stablecoins & Chains panel state (merged from StablecoinWalletScreen)
  String _selectedStableAsset = 'USDC';
  String _selectedNetwork = 'solana';
  String? _depositAddress;
  bool _loadingAddress = false;
  bool _withdrawingCrypto = false;
  final TextEditingController _cryptoDestCtrl = TextEditingController();
  final TextEditingController _cryptoAmountCtrl =
      TextEditingController(text: '25');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await Provider.of<BankingService>(context, listen: false)
          .refreshGlobalDashboard();
      if (mounted) {
        _refreshDepositAddress();
      }
    });
  }

  @override
  void dispose() {
    _recipientCtrl.dispose();
    _ibanOrRoutingCtrl.dispose();
    _amountCtrl.dispose();
    _cryptoDestCtrl.dispose();
    _cryptoAmountCtrl.dispose();
    super.dispose();
  }

  String _formatAmount(double amount) {
    final parts = amount.toStringAsFixed(2).split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '$intPart.${parts[1]}';
  }

  Future<void> _refreshDepositAddress() async {
    if (!mounted) return;
    setState(() => _loadingAddress = true);
    if (ApiService.baseUrl.trim().isNotEmpty ||
        ApiService.authBaseUrl.trim().isNotEmpty) {
      final res = await ApiService.fetchDepositAddress(
        asset: _selectedStableAsset,
        network: _selectedNetwork,
      );
      if (mounted && res['address'] != null) {
        setState(() {
          _depositAddress = res['address']?.toString();
          _loadingAddress = false;
        });
        return;
      }
    }
    if (!mounted) return;
    final bank = Provider.of<BankingService>(context, listen: false);
    setState(() {
      _depositAddress = bank.isDemoSession
          ? _demoAddressForNetwork(_selectedNetwork)
          : null;
      _loadingAddress = false;
    });
  }

  String _demoAddressForNetwork(String netId) {
    switch (netId) {
      case 'solana':
        return '9xTranzfaSolUSDC8vQmP3L7zRkDemoAddress42';
      case 'tron':
        return 'TTranzfaTRC20UsdtDemo7vN9qLmP4xZk8W3a';
      default:
        return '0x71CTranzfaEvmChainDemoAddress92a4E8';
    }
  }

  Future<void> _sendOnChain() async {
    final addr = _cryptoDestCtrl.text.trim();
    final amt = double.tryParse(_cryptoAmountCtrl.text.trim()) ?? 0;
    if (addr.length < 10 || amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid destination wallet address and amount.'),
        ),
      );
      return;
    }

    setState(() => _withdrawingCrypto = true);
    final bank = Provider.of<BankingService>(context, listen: false);
    final res = await bank.executeStablecoinWithdrawal(
      asset: _selectedStableAsset,
      network: _selectedNetwork,
      walletAddress: addr,
      amount: amt,
    );
    if (!mounted) return;
    setState(() => _withdrawingCrypto = false);

    if (res['success'] == true) {
      _cryptoDestCtrl.clear();
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => TransactionReceiptScreen(
            recipientName: addr,
            bankName: '$_selectedStableAsset ($_selectedNetwork)',
            amount: amt,
            currencySymbol: '\$',
            transactionRef: res['reference']?.toString() ?? 'DIG-TX',
            dateTimeText: DateTime.now().toString().substring(0, 16),
            transactionFee: _selectedNetwork == 'tron' ? '0.50' : '0.10',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message']?.toString() ?? 'Withdrawal failed.'),
        ),
      );
    }
  }

  void _openDepositSheet(BuildContext context, TranzfaTokens t) {
    int depositMode = 0; // 0: Crypto Rail (USDC/USDT), 1: Virtual Bank Wire
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final bank = Provider.of<BankingService>(ctx);
          final networks = bank.globalNetworks;
          final details = bank.globalBankDetails;
          return Container(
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
                    'Fund Global Dollar Hub',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Deposit USDC/USDT via Solana or TRC-20, or receive USD/EUR bank wires.',
                    style: TextStyle(color: t.textMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _modalChoiceChip(
                        t: t,
                        label: 'Crypto (USDC / USDT)',
                        selected: depositMode == 0,
                        onTap: () => setModal(() => depositMode = 0),
                      ),
                      const SizedBox(width: 8),
                      _modalChoiceChip(
                        t: t,
                        label: 'USD / EUR Wire',
                        selected: depositMode == 1,
                        onTap: () => setModal(() => depositMode = 1),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (depositMode == 0) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: ['USDC', 'USDT'].map((asset) {
                        final active = _selectedStableAsset == asset;
                        return ChoiceChip(
                          label: Text(asset),
                          selected: active,
                          onSelected: (_) {
                            setState(() => _selectedStableAsset = asset);
                            setModal(() {});
                            _refreshDepositAddress();
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: networks.map((net) {
                        final active = _selectedNetwork == net.networkId;
                        return ChoiceChip(
                          label: Text('${net.name} (\$${net.feeUsd})'),
                          selected: active,
                          onSelected: (_) {
                            setState(() => _selectedNetwork = net.networkId);
                            setModal(() {});
                            _refreshDepositAddress();
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TranzfaSurfaceCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$_selectedStableAsset ADDRESS (${_selectedNetwork.toUpperCase()})',
                                  style: TextStyle(
                                    color: t.textAccent,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _loadingAddress
                                      ? 'Generating deposit address...'
                                      : (_depositAddress ??
                                          'Sign in to fetch live deposit address'),
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_depositAddress != null)
                            IconButton(
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(text: _depositAddress!),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Deposit address copied'),
                                  ),
                                );
                              },
                              icon: Icon(
                                Iconsax.copy,
                                color: t.textAccent,
                                size: 18,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ] else ...[
                    _bankRailCard(
                      t: t,
                      icon: Iconsax.dollar_square,
                      eyebrow: 'USD ACH & WIRE (${details.usdBankName})',
                      primary: details.usdAccountNumber.isNotEmpty
                          ? 'Acct: ${details.usdAccountNumber} • Routing: ${details.usdRoutingNumber}'
                          : 'Sign in to provision USD ACH & Wire details',
                      secondary: details.usdSwiftCode.isNotEmpty
                          ? 'SWIFT: ${details.usdSwiftCode}'
                          : null,
                      copyValue: details.usdAccountNumber,
                      copyLabel: 'USD account copied',
                    ),
                    const SizedBox(height: 10),
                    TranzfaSecondaryButton(
                      label: 'View All USD / EUR / GBP Details',
                      onPressed: () {
                        Navigator.pop(ctx);
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const TranzfaAccountDetailsModal(),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openCashOutToNairaSheet(
    BuildContext context,
    TranzfaTokens t, {
    String initialAsset = 'USDC',
  }) {
    final bank = Provider.of<BankingService>(context, listen: false);
    final banks = CoreBankingService.getCommercialBanks();
    final amountCtrl = TextEditingController(text: '50');
    final acctCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final pinCtrl = TextEditingController();

    String selectedAsset = initialAsset;
    String settlementTarget = 'BANK'; // WALLET or BANK
    BankInfo selectedBank = banks.first;
    bool submitting = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) => TranzfaModalDisposalScope(
        onDispose: () {
          amountCtrl.dispose();
          acctCtrl.dispose();
          nameCtrl.dispose();
          pinCtrl.dispose();
        },
        child: StatefulBuilder(
          builder: (ctx, setModal) {
            final srcAmount =
                double.tryParse(amountCtrl.text.replaceAll(',', '').trim()) ??
                    0.0;
            final rate = bank.getExchangeRate(selectedAsset, 'NGN');
            final netNgn = srcAmount > 0 ? srcAmount * rate * 0.9975 : 0.0;
            final availableAssetBal = bank.accounts
                    .where((a) => a.code == selectedAsset)
                    .firstOrNull
                    ?.balance ??
                0.0;

            return Container(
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
                      'Cash Out Dollars → Naira',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '1-tap instant conversion & settlement to your Nigerian bank or NGN wallet.',
                      style: TextStyle(color: t.textMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: ['USDC', 'USDT', 'USD', 'EUR', 'GBP'].map((c) {
                          final active = selectedAsset == c;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(c),
                              selected: active,
                              onSelected: (_) =>
                                  setModal(() => selectedAsset = c),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Available $selectedAsset balance: ${_formatAmount(availableAssetBal)}',
                      style: TextStyle(
                        color: t.textAccent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: amountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setModal(() {}),
                      decoration: InputDecoration(
                        labelText: 'Cash-Out Amount ($selectedAsset)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: t.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'YOU RECEIVE (INSTANT NGN)',
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '₦${_formatAmount(netNgn)}',
                                  style: TextStyle(
                                    color: t.jade,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '1 $selectedAsset ≈ ₦${rate.toStringAsFixed(0)}',
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _modalChoiceChip(
                          t: t,
                          label: 'Nigerian Bank',
                          selected: settlementTarget == 'BANK',
                          onTap: () =>
                              setModal(() => settlementTarget = 'BANK'),
                        ),
                        const SizedBox(width: 8),
                        _modalChoiceChip(
                          t: t,
                          label: 'My NGN Wallet',
                          selected: settlementTarget == 'WALLET',
                          onTap: () =>
                              setModal(() => settlementTarget = 'WALLET'),
                        ),
                      ],
                    ),
                    if (settlementTarget == 'BANK') ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<BankInfo>(
                        initialValue: selectedBank,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Destination Nigerian Bank',
                        ),
                        items: banks
                            .map(
                              (b) => DropdownMenuItem(
                                value: b,
                                child: Text(
                                  b.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setModal(() => selectedBank = val);
                        },
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: acctCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 10,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: '10-Digit Account Number',
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Beneficiary Name (optional)',
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: pinCtrl,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      decoration: const InputDecoration(
                        labelText: '4-Digit Transaction PIN',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 14),
                    TranzfaPrimaryButton(
                      label: netNgn > 0
                          ? 'Cash Out ₦${_formatAmount(netNgn)}'
                          : 'Confirm Cash Out',
                      isLoading: submitting,
                      onPressed: () async {
                        if (srcAmount < 1.0) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Minimum cash-out amount is 1.00.'),
                            ),
                          );
                          return;
                        }
                        if (settlementTarget == 'BANK' &&
                            !RegExp(r'^\d{10}$')
                                .hasMatch(acctCtrl.text.trim())) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Enter a valid 10-digit Nigerian account number.',
                              ),
                            ),
                          );
                          return;
                        }
                        if (pinCtrl.text.trim().length != 4) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Enter your 4-digit PIN.'),
                            ),
                          );
                          return;
                        }
                        final nav = Navigator.of(context);
                        final messenger = ScaffoldMessenger.of(context);
                        setModal(() => submitting = true);
                        final res = await bank.executeNairaOfframp(
                          sourceAsset: selectedAsset,
                          amount: srcAmount,
                          pin: pinCtrl.text.trim(),
                          settlementTarget: settlementTarget,
                          destinationBankCode: selectedBank.code,
                          destinationBankName: selectedBank.name,
                          destinationAccountNumber: acctCtrl.text.trim(),
                          destinationAccountName: nameCtrl.text.trim(),
                        );
                        if (!mounted) return;
                        setModal(() => submitting = false);
                        if (res['success'] == true) {
                          nav.pop();
                          final settledNgn =
                              (res['destinationAmount'] as num?)?.toDouble() ??
                                  netNgn;
                          nav.push(
                            MaterialPageRoute(
                              builder: (_) => TransactionReceiptScreen(
                                recipientName: settlementTarget == 'WALLET'
                                    ? 'Tranzfa Naira Wallet'
                                    : (nameCtrl.text.trim().isNotEmpty
                                        ? nameCtrl.text.trim()
                                        : selectedBank.name),
                                bankName: settlementTarget == 'WALLET'
                                    ? '$selectedAsset → NGN Instant Credit'
                                    : '${selectedBank.name} • ${acctCtrl.text.trim()}',
                                amount: settledNgn,
                                currencySymbol: '₦',
                                transactionRef:
                                    res['reference']?.toString() ?? 'OFR-TXN',
                                dateTimeText:
                                    DateTime.now().toString().substring(0, 16),
                                transactionFee: '0.25% FX Spread',
                              ),
                            ),
                          );
                        } else {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                res['message']?.toString() ??
                                    'Unable to complete cash-out.',
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _openGlobalSendSheet(BuildContext context, TranzfaTokens t) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Container(
          padding: EdgeInsets.fromLTRB(
            20,
            18,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: t.border)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Global Wire Transfer',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: ['USD', 'EUR', 'GBP'].map((c) {
                    final active = _sendCurrency == c;
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: TranzfaSurfaceCard(
                          highlighted: active,
                          radius: 10,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          onTap: () => setModal(() => _sendCurrency = c),
                          child: Center(
                            child: Text(
                              c,
                              style: TextStyle(
                                color: active ? Colors.white : t.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _recipientCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Beneficiary Full Name / Company',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _ibanOrRoutingCtrl,
                  decoration: const InputDecoration(
                    labelText: 'IBAN / ACH Routing & Account Number',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Amount ($_sendCurrency)',
                  ),
                ),
                const SizedBox(height: 16),
                TranzfaPrimaryButton(
                  label: 'Send $_sendCurrency Wire',
                  isLoading: _sending,
                  onPressed: () async {
                    final amt = double.tryParse(_amountCtrl.text.trim()) ?? 0;
                    final rec = _recipientCtrl.text.trim();
                    final acct = _ibanOrRoutingCtrl.text.trim();
                    if (rec.isEmpty ||
                        acct.length < 4 ||
                        !amt.isFinite ||
                        amt <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Enter a beneficiary, account/IBAN, and valid positive amount.',
                          ),
                        ),
                      );
                      return;
                    }
                    final messenger = ScaffoldMessenger.of(context);
                    final nav = Navigator.of(context);
                    final bank =
                        Provider.of<BankingService>(context, listen: false);
                    setModal(() => _sending = true);
                    final res = await bank.executeGlobalTransfer(
                      recipientType: 'BANK_WIRE',
                      recipient: rec,
                      amount: amt,
                      currency: _sendCurrency,
                      bankDetails: {'account': acct},
                    );
                    if (!mounted) return;
                    setModal(() => _sending = false);
                    nav.pop();
                    if (res['success'] == true) {
                      nav.push(
                        MaterialPageRoute(
                          builder: (_) => TransactionReceiptScreen(
                            recipientName: rec,
                            bankName: '$_sendCurrency Global Wire',
                            amount: amt,
                            currencySymbol: _sendCurrency == 'EUR'
                                ? '€'
                                : (_sendCurrency == 'GBP' ? '£' : '\$'),
                            transactionRef:
                                res['reference']?.toString() ?? 'GLB-WIRE',
                            dateTimeText:
                                DateTime.now().toString().substring(0, 16),
                            transactionFee: '2.50',
                          ),
                        ),
                      );
                    } else {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            res['message']?.toString() ?? 'Wire failed.',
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
    );
  }

  Widget _modalChoiceChip({
    required TranzfaTokens t,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: TranzfaSurfaceCard(
        highlighted: selected,
        radius: 12,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        onTap: onTap,
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? Colors.white : t.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bank = Provider.of<BankingService>(context);
    final fiatWallets = bank.globalFiatAccounts;
    final stablecoins = bank.stablecoinAccounts;
    final details = bank.globalBankDetails;
    final usdNgnRate = bank.getExchangeRate('USD', 'NGN');

    final fiatUsdEq = fiatWallets.fold<double>(
      0.0,
      (sum, a) => sum + (a.balance * bank.getExchangeRate(a.code, 'USD')),
    );
    final stableUsdEq =
        stablecoins.fold<double>(0.0, (sum, a) => sum + a.balance);
    final totalDollarHub = fiatUsdEq + stableUsdEq;

    return Scaffold(
      backgroundColor: t.bg,
      extendBody: widget.asNavTab,
      floatingActionButton:
          widget.asNavTab ? const TranzfaFloatingAiButton() : null,
      bottomNavigationBar: widget.asNavTab
          ? TranzfaHomeNavBar(
              currentIndex: 2,
              onSelect: (index) {
                if (index == 2) return;
                switch (index) {
                  case 0:
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(
                        builder: (_) => const DashboardScreen(),
                      ),
                      (_) => false,
                    );
                    break;
                  case 1:
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) => const SendMoneyScreen(asNavTab: true),
                      ),
                    );
                    break;
                  case 3:
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ProfileScreen()),
                    );
                    break;
                }
              },
            )
          : null,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          bottom: !widget.asNavTab,
          child: Column(
            children: [
              TranzfaBackHeader(
                title: 'International Account',
                showBackButton:
                    !widget.asNavTab || Navigator.of(context).canPop(),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    8,
                    20,
                    widget.asNavTab ? 128 : 28,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── UNIFIED KAST-STYLE DIGITAL DOLLAR HUB HERO ──
                      TranzfaGradientCard(
                        radius: 22,
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'DIGITAL DOLLAR HUB',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.78),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '2% Cashback • \$${bank.globalCashbackUsd.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '\$${_formatAmount(totalDollarHub)}',
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  color: Colors.white,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '≈ ₦${_formatAmount(totalDollarHub * usdNgnRate)} • USD, EUR, GBP & USDC/USDT',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.82),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: _heroAction(
                                    label: 'Deposit',
                                    icon: Iconsax.arrow_down_2,
                                    onTap: () => _openDepositSheet(context, t),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: _heroAction(
                                    key: const Key('globalCashOutBtn'),
                                    label: 'Cash Out ₦',
                                    icon: Iconsax.money_send,
                                    onTap: () =>
                                        _openCashOutToNairaSheet(context, t),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: _heroAction(
                                    label: 'Send Wire',
                                    icon: Iconsax.send_2,
                                    onTap: () =>
                                        _openGlobalSendSheet(context, t),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: _heroAction(
                                    key: const Key('globalDollarCardBtn'),
                                    label: 'Dollar Visa Card',
                                    icon: Iconsax.card,
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => const CardsScreen(
                                          initialFilterIndex: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: _heroAction(
                                    label: 'FX Swap',
                                    icon: Iconsax.arrow_swap_horizontal,
                                    onTap: () => showModalBottomSheet(
                                      context: context,
                                      isScrollControlled: true,
                                      backgroundColor: Colors.transparent,
                                      builder: (_) => const FxSwapModal(),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // ── CLEAN 3-PILL HUB MODE SWITCHER ──
                      Row(
                        children: [
                          _segmentPill(t, 0, 'Overview'),
                          const SizedBox(width: 8),
                          _segmentPill(t, 1, 'USDC / USDT'),
                          const SizedBox(width: 8),
                          _segmentPill(t, 2, 'Bank Details'),
                        ],
                      ),
                      const SizedBox(height: 16),

                      if (_segmentIndex == 0)
                        _buildOverviewSegment(
                          t,
                          bank,
                          fiatWallets,
                          stablecoins,
                          usdNgnRate,
                        )
                      else if (_segmentIndex == 1)
                        _buildCryptoSegment(t, bank, stablecoins)
                      else
                        _buildBankAccountsSegment(t, details),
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

  Widget _segmentPill(TranzfaTokens t, int index, String label) {
    final selected = _segmentIndex == index;
    return Expanded(
      child: GestureDetector(
        key: Key('globalSegment_$index'),
        onTap: () {
          setState(() => _segmentIndex = index);
          if (index == 1 && _depositAddress == null && !_loadingAddress) {
            _refreshDepositAddress();
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? t.textAccent : t.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? t.textAccent : t.border),
          ),
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                color: selected
                    ? (t.isDark ? AppTheme.darkBg : Colors.white)
                    : t.textMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewSegment(
    TranzfaTokens t,
    BankingService bank,
    List fiatWallets,
    List stablecoins,
    double usdNgnRate,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1-Tap Cash Out Dollars -> Nigerian Bank Spotlight Card
        TranzfaSurfaceCard(
          key: const Key('globalQuickCashOutCard'),
          padding: const EdgeInsets.all(16),
          onTap: () => _openCashOutToNairaSheet(context, t),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: t.iconBadgeDecoration(radius: 13),
                child: Icon(Iconsax.convert, color: t.iconColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cash Out Dollars → Naira Bank',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Instant USDC / USD payout to GTBank, Access, OPay & more • \$1 = ₦${usdNgnRate.toStringAsFixed(0)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.textMuted, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: t.textAccent),
            ],
          ),
        ),
        const SizedBox(height: 16),

        Text(
          'STABLECOINS (SOLANA • TRC-20 • BASE)',
          style: TextStyle(
            fontFamily: 'Inter',
            color: t.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 10),
        ...stablecoins.map(
          (acc) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TranzfaSurfaceCard(
              padding: const EdgeInsets.all(15),
              onTap: () {
                setState(() {
                  _selectedStableAsset = acc.code;
                  _segmentIndex = 1;
                });
                _refreshDepositAddress();
              },
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: t.tileDecoration(radius: 12),
                    alignment: Alignment.center,
                    child: Text(
                      acc.flag,
                      style: const TextStyle(fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${acc.name} (${acc.code})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Tap to deposit or send on Solana / TRC-20',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: t.textMuted, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '\$${_formatAmount(acc.balance)}',
                    style: TextStyle(
                      color: t.textAccent,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),

        Text(
          'FOREIGN CURRENCY ACCOUNTS',
          style: TextStyle(
            fontFamily: 'Inter',
            color: t.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 10),
        ...fiatWallets.map(
          (acc) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TranzfaSurfaceCard(
              padding: const EdgeInsets.all(15),
              onTap: () {
                bank.setSelectedAccountId(acc.id);
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) => const FxSwapModal(),
                );
              },
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: t.tileDecoration(radius: 12),
                    alignment: Alignment.center,
                    child: Text(
                      acc.flag,
                      style: const TextStyle(fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${acc.name} (${acc.code})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          acc.routingOrIban,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: t.textMuted, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${acc.symbol}${_formatAmount(acc.balance)}',
                    style: TextStyle(
                      color: t.textAccent,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCryptoSegment(
    TranzfaTokens t,
    BankingService bank,
    List stablecoins,
  ) {
    final networks = bank.globalNetworks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: ['USDC', 'USDT', 'USDe'].map((code) {
            final active = _selectedStableAsset == code;
            final bal = stablecoins
                    .where((a) => a.code == code)
                    .firstOrNull
                    ?.balance ??
                0.0;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: TranzfaSurfaceCard(
                  highlighted: active,
                  radius: 14,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  onTap: () {
                    setState(() => _selectedStableAsset = code);
                    _refreshDepositAddress();
                  },
                  child: Column(
                    children: [
                      Text(
                        code,
                        style: TextStyle(
                          color: active ? Colors.white : t.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '\$${bal.toStringAsFixed(2)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: active
                              ? Colors.white.withValues(alpha: 0.84)
                              : t.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        Text(
          'BLOCKCHAIN RAIL',
          style: TextStyle(
            color: t.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: networks.map((net) {
            final active = _selectedNetwork == net.networkId;
            return GestureDetector(
              onTap: () {
                setState(() => _selectedNetwork = net.networkId);
                _refreshDepositAddress();
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                decoration: active
                    ? BoxDecoration(
                        gradient: t.brandButtonGradient,
                        borderRadius: BorderRadius.circular(10),
                      )
                    : t.tileDecoration(radius: 10),
                child: Text(
                  '${net.name} (\$${net.feeUsd})',
                  style: TextStyle(
                    color: active ? Colors.white : t.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        TranzfaSurfaceCard(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'RECEIVE $_selectedStableAsset ADDRESS (${_selectedNetwork.toUpperCase()})',
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _loadingAddress
                          ? 'Loading address...'
                          : (_depositAddress ??
                              'Sign in to fetch live deposit address'),
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (_depositAddress != null)
                    IconButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _depositAddress!));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Deposit address copied')),
                        );
                      },
                      icon: Icon(Iconsax.copy, color: t.textAccent, size: 18),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TranzfaSurfaceCard(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SEND $_selectedStableAsset ON-CHAIN',
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _cryptoDestCtrl,
                decoration: const InputDecoration(
                  labelText: 'Destination Wallet Address',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _cryptoAmountCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Amount ($_selectedStableAsset)',
                ),
              ),
              const SizedBox(height: 12),
              TranzfaPrimaryButton(
                label: 'Send $_selectedStableAsset',
                isLoading: _withdrawingCrypto,
                onPressed: _sendOnChain,
              ),
              const SizedBox(height: 10),
              TranzfaSecondaryButton(
                label: 'Cash Out $_selectedStableAsset → Naira Bank',
                onPressed: () => _openCashOutToNairaSheet(
                  context,
                  t,
                  initialAsset: _selectedStableAsset,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBankAccountsSegment(TranzfaTokens t, dynamic details) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'GLOBAL VIRTUAL RECEIVING ACCOUNTS',
          style: TextStyle(
            fontFamily: 'Inter',
            color: t.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 10),
        _bankRailCard(
          t: t,
          icon: Iconsax.dollar_square,
          eyebrow: 'USD ACH & WIRE (${details.usdBankName})',
          primary: details.usdAccountNumber.isNotEmpty
              ? 'Acct: ${details.usdAccountNumber} • Routing: ${details.usdRoutingNumber}'
              : 'Sign in to provision USD ACH & Wire details',
          secondary: details.usdSwiftCode.isNotEmpty
              ? 'SWIFT: ${details.usdSwiftCode}'
              : null,
          copyValue: details.usdAccountNumber,
          copyLabel: 'USD account copied',
        ),
        if (details.eurIban.isNotEmpty) ...[
          const SizedBox(height: 10),
          _bankRailCard(
            t: t,
            icon: Iconsax.bank,
            eyebrow: 'EUR SEPA IBAN (${details.eurBankName})',
            primary: details.eurIban,
            secondary: 'BIC/SWIFT: ${details.eurBicSwift}',
            copyValue: details.eurIban,
            copyLabel: 'EUR IBAN copied',
          ),
        ],
        if (details.gbpAccountNumber.isNotEmpty) ...[
          const SizedBox(height: 10),
          _bankRailCard(
            t: t,
            icon: Iconsax.global,
            eyebrow: 'GBP FASTER PAYMENTS (${details.gbpBankName})',
            primary:
                'Acct: ${details.gbpAccountNumber} • Sort: ${details.gbpSortCode}',
            copyValue: details.gbpAccountNumber,
            copyLabel: 'GBP account number copied',
          ),
        ],
        const SizedBox(height: 14),
        TranzfaPrimaryButton(
          label: 'Send International Wire',
          onPressed: () => _openGlobalSendSheet(context, t),
        ),
      ],
    );
  }

  Widget _bankRailCard({
    required TranzfaTokens t,
    required IconData icon,
    required String eyebrow,
    required String primary,
    String? secondary,
    required String copyValue,
    required String copyLabel,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: t.iconBadgeDecoration(radius: 12),
            child: Icon(icon, color: t.iconColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: t.textAccent,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  primary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: t.textPrimary,
                  ),
                ),
                if (secondary != null && secondary.isNotEmpty)
                  Text(
                    secondary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      color: t.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          if (copyValue.isNotEmpty)
            IconButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: copyValue));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(copyLabel),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              icon: Icon(Iconsax.copy, color: t.textAccent, size: 18),
            ),
        ],
      ),
    );
  }

  Widget _heroAction({
    Key? key,
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 14),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
