import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/ApiService.dart';
import '../services/BankingService.dart';
import '../widgets/FxSwapModal.dart';
import '../widgets/TranzfaUi.dart';
import 'TransactionReceiptScreen.dart';

class StablecoinWalletScreen extends StatefulWidget {
  final String assetCode;

  const StablecoinWalletScreen({super.key, this.assetCode = 'USDC'});

  @override
  State<StablecoinWalletScreen> createState() => _StablecoinWalletScreenState();
}

class _StablecoinWalletScreenState extends State<StablecoinWalletScreen> {
  late String _selectedAsset;
  String _selectedNetwork = 'solana';
  String? _depositAddress;
  bool _loadingAddress = false;
  bool _withdrawing = false;

  final TextEditingController _walletCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController(text: '50');

  @override
  void initState() {
    super.initState();
    _selectedAsset = widget.assetCode;
    _refreshAddress();
  }

  @override
  void dispose() {
    _walletCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshAddress() async {
    setState(() => _loadingAddress = true);
    if (ApiService.baseUrl.trim().isNotEmpty) {
      final res = await ApiService.fetchDepositAddress(
        asset: _selectedAsset,
        network: _selectedNetwork,
      );
      if (mounted) {
        setState(() {
          _depositAddress = res['address']?.toString();
          _loadingAddress = false;
        });
      }
      return;
    }
    if (!mounted) return;
    final bank = Provider.of<BankingService>(context, listen: false);
    setState(() {
      _depositAddress = bank.isDemoSession
          ? (_selectedNetwork == 'solana'
              ? '9xTranzfaSolUSDC8vQmP3L7zRkDemoAddress42'
              : '0x71CTranzfaBaseEvmDemoAddress92a4')
          : null;
      _loadingAddress = false;
    });
  }

  Future<void> _sendOnChain() async {
    final addr = _walletCtrl.text.trim();
    final amt = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (addr.length < 10 || amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid destination wallet address and amount.'),
        ),
      );
      return;
    }

    setState(() => _withdrawing = true);
    final bank = Provider.of<BankingService>(context, listen: false);
    final res = await bank.executeStablecoinWithdrawal(
      asset: _selectedAsset,
      network: _selectedNetwork,
      walletAddress: addr,
      amount: amt,
    );
    if (!mounted) return;
    setState(() => _withdrawing = false);

    if (res['success'] == true) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => TransactionReceiptScreen(
            recipientName: addr,
            bankName: '$_selectedAsset ($_selectedNetwork)',
            amount: amt,
            currencySymbol: '\$',
            transactionRef: res['reference']?.toString() ?? 'DIG-TX',
            dateTimeText: DateTime.now().toString().substring(0, 16),
            transactionFee: '0.10',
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

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bank = Provider.of<BankingService>(context);
    final stablecoins = bank.stablecoinAccounts;
    final networks = bank.globalNetworks;
    final totalUsd =
        stablecoins.fold<double>(0.0, (sum, a) => sum + a.balance);

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              const TranzfaBackHeader(title: 'Tranzfa Stablecoins'),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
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
                              'DIGITAL DOLLAR TREASURY',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.78),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '\$${totalUsd.toStringAsFixed(2)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Send & receive USDC / USDT on Solana, Base, Polygon, and Ethereum',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: ['USDC', 'USDT', 'USDe'].map((code) {
                          final active = _selectedAsset == code;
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
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 12,
                                ),
                                onTap: () {
                                  setState(() => _selectedAsset = code);
                                  _refreshAddress();
                                },
                                child: Column(
                                  children: [
                                    Text(
                                      code,
                                      style: TextStyle(
                                        color: active
                                            ? Colors.white
                                            : t.textPrimary,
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
                      const SizedBox(height: 16),
                      Text(
                        'SELECT BLOCKCHAIN RAIL',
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
                              _refreshAddress();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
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
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      TranzfaSurfaceCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'RECEIVE $_selectedAsset DEPOSIT ADDRESS',
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _loadingAddress
                                        ? 'Loading address...'
                                        : (_depositAddress ??
                                            'Connect server or demo login to view address'),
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
                                      Clipboard.setData(
                                        ClipboardData(text: _depositAddress!),
                                      );
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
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
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      TranzfaSurfaceCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SEND $_selectedAsset ON-CHAIN',
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _walletCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Destination Wallet Address',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _amountCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: 'Amount ($_selectedAsset)',
                              ),
                            ),
                            const SizedBox(height: 14),
                            TranzfaPrimaryButton(
                              label: 'Send $_selectedAsset',
                              isLoading: _withdrawing,
                              onPressed: _sendOnChain,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      TranzfaSecondaryButton(
                        label: 'Swap $_selectedAsset ↔ NGN / USD',
                        onPressed: () => showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const FxSwapModal(),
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
}
