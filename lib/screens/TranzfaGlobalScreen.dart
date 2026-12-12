import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/BankingService.dart';
import '../widgets/FxSwapModal.dart';
import '../widgets/TranzfaAccountDetailsModal.dart';
import '../widgets/TranzfaUi.dart';
import 'DashboardScreen.dart';
import 'ProfileScreen.dart';
import 'SendMoneyScreen.dart';
import 'StablecoinWalletScreen.dart';
import 'TransactionReceiptScreen.dart';

class TranzfaGlobalScreen extends StatefulWidget {
  final bool asNavTab;

  const TranzfaGlobalScreen({super.key, this.asNavTab = false});

  @override
  State<TranzfaGlobalScreen> createState() => _TranzfaGlobalScreenState();
}

class _TranzfaGlobalScreenState extends State<TranzfaGlobalScreen> {
  final TextEditingController _recipientCtrl = TextEditingController();
  final TextEditingController _ibanOrRoutingCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController(text: '100');
  String _sendCurrency = 'USD';
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Provider.of<BankingService>(context, listen: false)
            .refreshGlobalDashboard();
      }
    });
  }

  @override
  void dispose() {
    _recipientCtrl.dispose();
    _ibanOrRoutingCtrl.dispose();
    _amountCtrl.dispose();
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
                    if (rec.isEmpty || acct.length < 4 || !amt.isFinite || amt <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Enter a beneficiary, account/IBAN, and valid positive amount.'),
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
                            dateTimeText: DateTime.now()
                                .toString()
                                .substring(0, 16),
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

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bank = Provider.of<BankingService>(context);
    final fiatWallets = bank.globalFiatAccounts;
    final details = bank.globalBankDetails;

    final totalUsdEq = fiatWallets.fold<double>(
      0.0,
      (sum, a) => sum + (a.balance * bank.getExchangeRate(a.code, 'USD')),
    );

    return Scaffold(
      backgroundColor: t.bg,
      extendBody: widget.asNavTab,
      floatingActionButton: widget.asNavTab
          ? const TranzfaFloatingAiButton()
          : null,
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
                      TranzfaGradientCard(
                        radius: 22,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'GLOBAL MULTI-CURRENCY TREASURY',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.78),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 8),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '\$${_formatAmount(totalUsdEq)}',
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
                              'Hold USD, EUR, and GBP with virtual ACH & SEPA details',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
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
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _heroAction(
                                    label: 'Receive',
                                    icon: Iconsax.arrow_down_2,
                                    onTap: () => showModalBottomSheet(
                                      context: context,
                                      isScrollControlled: true,
                                      backgroundColor: Colors.transparent,
                                      builder: (_) =>
                                          const TranzfaAccountDetailsModal(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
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
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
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
                      ...fiatWallets.map((acc) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: TranzfaSurfaceCard(
                              padding: const EdgeInsets.all(16),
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
                                    width: 42,
                                    height: 42,
                                    decoration: t.tileDecoration(radius: 13),
                                    alignment: Alignment.center,
                                    child: Text(
                                      acc.flag,
                                      style: const TextStyle(fontSize: 20),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${acc.name} (${acc.code})',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: t.textPrimary,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          acc.routingOrIban,
                                          style: TextStyle(
                                            color: t.textMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${acc.symbol}${_formatAmount(acc.balance)}',
                                    style: TextStyle(
                                      color: t.textAccent,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )),
                      if (details.usdAccountNumber.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        TranzfaSurfaceCard(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'USD ACH & WIRE RECEIVING ACCOUNT',
                                      style: TextStyle(
                                        color: t.textMuted,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Acct: ${details.usdAccountNumber} • Routing: ${details.usdRoutingNumber}',
                                      style: TextStyle(
                                        color: t.textPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    Text(
                                      details.usdBankName,
                                      style: TextStyle(
                                        color: t.textMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: details.usdAccountNumber),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('USD account copied'),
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
                      ],
                      if (details.eurIban.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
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
                                child: Icon(
                                  Iconsax.bank,
                                  color: t.iconColor,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'EUR SEPA IBAN (${details.eurBankName})',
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
                                      details.eurIban,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: t.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      'BIC/SWIFT: ${details.eurBicSwift}',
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
                              IconButton(
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: details.eurIban),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('EUR IBAN copied'),
                                      behavior: SnackBarBehavior.floating,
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
                      ],
                      if (details.gbpAccountNumber.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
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
                                child: Icon(
                                  Iconsax.global,
                                  color: t.iconColor,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'GBP FASTER PAYMENTS (${details.gbpBankName})',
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
                                      'Acct: ${details.gbpAccountNumber} • Sort: ${details.gbpSortCode}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: t.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(
                                      text: details.gbpAccountNumber,
                                    ),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'GBP account number copied',
                                      ),
                                      behavior: SnackBarBehavior.floating,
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
                      ],
                      const SizedBox(height: 16),
                      TranzfaSecondaryButton(
                        label: 'Open Standalone Stablecoins Hub',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const StablecoinWalletScreen(),
                          ),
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

  Widget _heroAction({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 15),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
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
