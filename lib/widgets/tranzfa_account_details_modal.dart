import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/banking_service.dart';

class TranzfaAccountDetailsModal extends StatelessWidget {
  const TranzfaAccountDetailsModal({super.key});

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
        backgroundColor: const Color(0xFF00C88C),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bankService = Provider.of<BankingService>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isDark ? const Color(0xFF081712) : Colors.white;
    final cardBg = isDark ? const Color(0xFF0F241C) : const Color(0xFFF4F7F5);
    final textColor = isDark ? Colors.white : const Color(0xFF0B1F17);
    final subtextColor = isDark ? const Color(0xFF7A9489) : const Color(0xFF6B7E76);
    final borderColor = isDark ? const Color(0xFF16382B) : const Color(0xFFE2EDE8);
    const green = Color(0xFF00C88C);

    final globalDetails = bankService.globalBankDetails;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: green.withOpacity(0.5), width: 1.5)),
      ),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 28,
          top: 16,
          left: 20,
          right: 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: subtextColor.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Title Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: green.withOpacity(0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Iconsax.bank, color: green, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tranzfa Account Details',
                            style: TextStyle(
                              color: textColor,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Global Bank Accounts & P2P Tag',
                            style: TextStyle(color: subtextColor, fontSize: 12),
                          ),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: subtextColor),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // TRANZFA TAG CARD
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00C88C), Color(0xFF0E4735)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TRANZFA P2P TAG',
                          style: TextStyle(
                            color: Colors.black87,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          bankService.userTag,
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Instant zero-fee global transfers',
                          style: TextStyle(color: Colors.black87, fontSize: 11),
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _copyToClipboard(context, bankService.userTag, 'Tranzfa Tag'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      ),
                      icon: const Icon(Iconsax.copy, size: 14, color: green),
                      label: const Text('Copy', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // NGN LOCAL ACCOUNT
              _buildAccountTile(
                context,
                title: 'Nigerian Naira (NGN NUBAN)',
                bankName: 'Sterling Bank / Tranzfa MFB',
                accountNumber: '0123456789',
                subDetail: 'Account Name: ${bankService.userFullName}',
                icon: Icons.flag,
                iconColor: const Color(0xFF00C88C),
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subtextColor: subtextColor,
              ),

              const SizedBox(height: 12),

              // USD GLOBAL ACCOUNT
              _buildAccountTile(
                context,
                title: 'United States Dollar (USD ACH/Wire)',
                bankName: globalDetails.usdBankName,
                accountNumber: globalDetails.usdAccountNumber,
                subDetail: 'Routing Number: ${globalDetails.usdRoutingNumber} • SWIFT: ${globalDetails.usdSwiftCode}',
                icon: Icons.attach_money,
                iconColor: const Color(0xFF4CAF50),
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subtextColor: subtextColor,
              ),

              const SizedBox(height: 12),

              // EUR GLOBAL IBAN
              _buildAccountTile(
                context,
                title: 'Euro SEPA Account (EUR IBAN)',
                bankName: globalDetails.eurBankName,
                accountNumber: globalDetails.eurIban,
                subDetail: 'BIC/SWIFT: ${globalDetails.eurBicSwift}',
                icon: Icons.euro,
                iconColor: const Color(0xFF2196F3),
                cardBg: cardBg,
                borderColor: borderColor,
                textColor: textColor,
                subtextColor: subtextColor,
              ),

              const SizedBox(height: 24),

              // SHARE BUTTON
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: () {
                    final text = '''
Tranzfa Account Details - ${bankService.userFullName}
----------------------------------------
Tranzfa Tag: ${bankService.userTag}
NGN Account: 0123456789 (Sterling Bank)
USD Account: ${globalDetails.usdAccountNumber} (Routing: ${globalDetails.usdRoutingNumber}, Bank: ${globalDetails.usdBankName})
EUR IBAN: ${globalDetails.eurIban} (BIC: ${globalDetails.eurBicSwift})
----------------------------------------
Powering Instant Global Transfers via Tranzfa
''';
                    _copyToClipboard(context, text, 'Full Account Details');
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                  ),
                  icon: const Icon(Iconsax.export, size: 18),
                  label: const Text(
                    'Share Tranzfa Account Details',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAccountTile(
    BuildContext context, {
    required String title,
    required String bankName,
    required String accountNumber,
    required String subDetail,
    required IconData icon,
    required Color iconColor,
    required Color cardBg,
    required Color borderColor,
    required Color textColor,
    required Color subtextColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(icon, color: iconColor, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: TextStyle(
                      color: subtextColor,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              GestureDetector(
                onTap: () => _copyToClipboard(context, accountNumber, title),
                child: Row(
                  children: const [
                    Icon(Iconsax.copy, size: 14, color: Color(0xFF00C88C)),
                    SizedBox(width: 4),
                    Text(
                      'Copy',
                      style: TextStyle(
                        color: Color(0xFF00C88C),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            accountNumber,
            style: TextStyle(
              color: textColor,
              fontSize: 17,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$bankName • $subDetail',
            style: TextStyle(color: subtextColor, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
