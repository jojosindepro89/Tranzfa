import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/banking_service.dart';

class GlobalReceiveScreen extends StatefulWidget {
  const GlobalReceiveScreen({super.key});

  @override
  State<GlobalReceiveScreen> createState() => _GlobalReceiveScreenState();
}

class _GlobalReceiveScreenState extends State<GlobalReceiveScreen> {
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  String _selectedAsset = 'USD';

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

  @override
  Widget build(BuildContext context) {
    final bankService = Provider.of<BankingService>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isDark ? const Color(0xFF040D0A) : const Color(0xFFF0F4F2);
    final cardBg = isDark ? const Color(0xFF0A1E17) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0B1F17);
    final subtextColor = isDark ? const Color(0xFF7A9489) : const Color(0xFF6B7E76);
    final borderColor = isDark ? const Color(0xFF14382B) : const Color(0xFFE0ECE6);

    final usdAcc = bankService.globalUsdAccount;
    final generatedLink = 'https://tranzfa.io/pay/${bankService.userTag}?amount=${_amountController.text.trim()}&asset=$_selectedAsset';

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Receive Global Payments', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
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
              // GENERATE PAYMENT LINK CARD
              Container(
                padding: const EdgeInsets.all(20),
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
                      children: const [
                        Icon(Iconsax.link, color: green, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Payment Request Link Generator',
                          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(16)),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedAsset,
                              dropdownColor: const Color(0xFF0E4735),
                              style: const TextStyle(color: green, fontWeight: FontWeight.bold),
                              items: ['USD', 'USDC', 'USDT', 'USDe', 'NGN'].map((a) => DropdownMenuItem(value: a, child: Text(a))).toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _selectedAsset = v);
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _amountController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            decoration: InputDecoration(
                              labelText: 'Requested Amount',
                              labelStyle: const TextStyle(color: Color(0xFF8BA398), fontSize: 12),
                              filled: true,
                              fillColor: Colors.black26,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                            ),
                            onChanged: (v) => setState(() {}),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    TextField(
                      controller: _noteController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Note (e.g. Freelance Invoice #982)',
                        labelStyle: const TextStyle(color: Color(0xFF8BA398), fontSize: 12),
                        filled: true,
                        fillColor: Colors.black26,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      ),
                    ),

                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: () => _copyToClipboard(context, generatedLink, 'Tranzfa Payment Request Link'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: green,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        ),
                        icon: const Icon(Iconsax.link_1, size: 16),
                        label: const Text('Copy Payment Request Link', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              Text(
                'USD Wire & ACH Deposit Details',
                style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    _tile(context, 'Bank Name:', usdAcc.bankName, textColor, subtextColor),
                    Divider(color: borderColor, height: 20),
                    _tile(context, 'Account Number:', usdAcc.accountNumber, textColor, subtextColor, isCopyable: true),
                    Divider(color: borderColor, height: 20),
                    _tile(context, 'Routing Number:', usdAcc.routingNumber, textColor, subtextColor, isCopyable: true),
                    Divider(color: borderColor, height: 20),
                    _tile(context, 'SWIFT Code:', usdAcc.swiftCode, textColor, subtextColor, isCopyable: true),
                  ],
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, String label, String val, Color textColor, Color subtextColor, {bool isCopyable = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: subtextColor, fontSize: 13)),
        Row(
          children: [
            Text(val, style: TextStyle(color: textColor, fontSize: 14, fontWeight: FontWeight.bold)),
            if (isCopyable) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _copyToClipboard(context, val, label),
                child: const Icon(Iconsax.copy, color: green, size: 16),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
