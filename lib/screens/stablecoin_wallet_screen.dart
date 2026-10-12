import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/banking_service.dart';

class StablecoinWalletScreen extends StatefulWidget {
  final String assetCode;

  const StablecoinWalletScreen({super.key, required this.assetCode});

  @override
  State<StablecoinWalletScreen> createState() => _StablecoinWalletScreenState();
}

class _StablecoinWalletScreenState extends State<StablecoinWalletScreen> {
  String _selectedNetwork = 'solana';
  bool _acknowledgedWarning = false;
  final TextEditingController _withdrawAddressController = TextEditingController();
  final TextEditingController _withdrawAmountController = TextEditingController();

  static const green = Color(0xFF00C88C);

  void _copyToClipboard(BuildContext context, String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.black, size: 18),
            const SizedBox(width: 8),
            Text('$label copied to clipboard!'),
          ],
        ),
        backgroundColor: green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  String _formatAmount(double amount) {
    final parts = amount.toStringAsFixed(2).split('.');
    final integerPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    return '$integerPart.${parts[1]}';
  }

  void _showWithdrawModal(BuildContext context, double availableBalance, String assetCode) {
    final bankService = Provider.of<BankingService>(context, listen: false);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            top: 20,
            left: 20,
            right: 20,
          ),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF040D0A) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: green.withOpacity(0.5), width: 1.5)),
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
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Withdraw $assetCode',
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Available Balance: \$${_formatAmount(availableBalance)} $assetCode on ${_selectedNetwork.toUpperCase()}',
                style: TextStyle(color: isDark ? const Color(0xFF7A9489) : Colors.grey[600], fontSize: 12),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _withdrawAddressController,
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
                decoration: InputDecoration(
                  labelText: 'Recipient Wallet Address',
                  labelStyle: const TextStyle(color: green),
                  filled: true,
                  fillColor: isDark ? const Color(0xFF0F241C) : const Color(0xFFF4F7F5),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: green, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _withdrawAmountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: TextStyle(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  labelText: 'Amount ($assetCode)',
                  labelStyle: const TextStyle(color: green),
                  filled: true,
                  fillColor: isDark ? const Color(0xFF0F241C) : const Color(0xFFF4F7F5),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: green, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () async {
                    final addr = _withdrawAddressController.text.trim();
                    final amt = double.tryParse(_withdrawAmountController.text.trim()) ?? 0.0;
                    if (addr.length < 10 || amt <= 0) return;

                    final res = await bankService.executeStablecoinWithdrawal(
                      asset: assetCode,
                      network: _selectedNetwork,
                      walletAddress: addr,
                      amount: amt,
                    );

                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(res['message'] ?? 'Withdrawal submitted!'),
                        backgroundColor: res['success'] == true ? green : Colors.redAccent,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                  ),
                  child: const Text('Submit Withdrawal Request', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bankService = Provider.of<BankingService>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isDark ? const Color(0xFF040D0A) : const Color(0xFFF0F4F2);
    final cardBg = isDark ? const Color(0xFF0A1E17) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0B1F17);
    final subtextColor = isDark ? const Color(0xFF7A9489) : const Color(0xFF6B7E76);
    final borderColor = isDark ? const Color(0xFF14382B) : const Color(0xFFE0ECE6);

    final dash = bankService.globalDashboard;
    final coin = dash.stablecoins.firstWhere((c) => c.code == widget.assetCode, orElse: () => dash.stablecoins.first);
    final netInfo = bankService.globalNetworks.firstWhere((n) => n.networkId == _selectedNetwork, orElse: () => bankService.globalNetworks.first);

    const dummyAddress = '7xKXtg2CW87d91TX5sV52W9z81nE3kG92';

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('${coin.name} (${coin.code}) Wallet', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: textColor, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // WALLET BALANCE CARD
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0E4735), Color(0xFF04241A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: green.withOpacity(0.4), width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'STABLECOIN BALANCE',
                          style: TextStyle(color: green.withOpacity(0.9), fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: green.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                          child: Text(coin.code, style: const TextStyle(color: green, fontSize: 10, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '\$${_formatAmount(coin.balance)}',
                      style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Available for instant card spending & transfers',
                      style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // NETWORK SELECTOR
              Text(
                'Select Blockchain Network',
                style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: borderColor),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _selectedNetwork,
                    dropdownColor: isDark ? const Color(0xFF0A1E17) : Colors.white,
                    style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 15),
                    items: bankService.globalNetworks
                        .map((n) => DropdownMenuItem(
                              value: n.networkId,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(n.name),
                                  Text('Fee: \$${n.feeUsd.toStringAsFixed(2)}', style: TextStyle(color: subtextColor, fontSize: 12)),
                                ],
                              ),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _selectedNetwork = val;
                          _acknowledgedWarning = false;
                        });
                      }
                    },
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // NETWORK WARNING BANNER
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2C1E04) : const Color(0xFFFFF7E6),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE5B800).withOpacity(0.5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Iconsax.warning_2, color: Color(0xFFE5B800), size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Network Compatibility Warning',
                          style: TextStyle(color: Color(0xFFE5B800), fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      netInfo.warningMessage,
                      style: TextStyle(color: isDark ? const Color(0xFFE0D0A0) : const Color(0xFF6B5A10), fontSize: 12, height: 1.35),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Checkbox(
                          value: _acknowledgedWarning,
                          activeColor: green,
                          onChanged: (v) => setState(() => _acknowledgedWarning = v ?? false),
                        ),
                        Expanded(
                          child: Text(
                            'I understand and confirm network selection',
                            style: TextStyle(color: textColor, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // DEPOSIT ADDRESS CARD & QR CODE
              if (_acknowledgedWarning) ...[
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: green.withOpacity(0.4), width: 1.5),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 150,
                          height: 150,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: CustomPaint(
                            painter: _SimpleQrPainter(),
                            child: const Center(
                              child: Icon(Iconsax.wallet, color: green, size: 20),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Deposit ${coin.code} on ${netInfo.name}',
                          style: const TextStyle(color: green, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          dummyAddress,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: textColor, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () => _copyToClipboard(context, dummyAddress, 'Deposit Address'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: green,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                          icon: const Icon(Iconsax.copy, size: 14),
                          label: const Text('Copy Deposit Address', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],

              // WITHDRAWAL ACTION BUTTON
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: () => _showWithdrawModal(context, coin.balance, coin.code),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: green, width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                  ),
                  icon: const Icon(Iconsax.export, color: green, size: 18),
                  label: Text('Withdraw ${coin.code}', style: const TextStyle(color: green, fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _SimpleQrPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.fill;

    canvas.drawRect(Rect.fromLTWH(0, 0, 36, 36), paint);
    canvas.drawRect(Rect.fromLTWH(6, 6, 24, 24), Paint()..color = Colors.white);
    canvas.drawRect(Rect.fromLTWH(10, 10, 16, 16), paint);

    canvas.drawRect(Rect.fromLTWH(size.width - 36, 0, 36, 36), paint);
    canvas.drawRect(Rect.fromLTWH(size.width - 30, 6, 24, 24), Paint()..color = Colors.white);
    canvas.drawRect(Rect.fromLTWH(size.width - 26, 10, 16, 16), paint);

    canvas.drawRect(Rect.fromLTWH(0, size.height - 36, 36, 36), paint);
    canvas.drawRect(Rect.fromLTWH(6, size.height - 30, 24, 24), Paint()..color = Colors.white);
    canvas.drawRect(Rect.fromLTWH(10, size.height - 26, 16, 16), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
