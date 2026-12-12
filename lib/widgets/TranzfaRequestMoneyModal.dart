import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/BankingService.dart';
import 'TranzfaUi.dart';

class TranzfaRequestMoneyModal extends StatefulWidget {
  const TranzfaRequestMoneyModal({super.key});

  @override
  State<TranzfaRequestMoneyModal> createState() =>
      _TranzfaRequestMoneyModalState();
}

class _TranzfaRequestMoneyModalState extends State<TranzfaRequestMoneyModal> {
  final TextEditingController _amountController =
      TextEditingController(text: '25000');
  final TextEditingController _noteController =
      TextEditingController(text: 'Invoice settlement');
  String _currency = 'NGN';

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bank = Provider.of<BankingService>(context);
    final tag = bank.userTag.isNotEmpty ? bank.userTag : '@tranzfa';
    final nuban = bank.ngnAccounts.first.accountNumber.isNotEmpty
        ? bank.ngnAccounts.first.accountNumber
        : '2048591823';
    final amount = _amountController.text.trim();
    final link =
        'https://pay.tranzfa.ng/${tag.replaceAll('@', '')}?currency=$_currency&amount=$amount';

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Request Money',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(Icons.close, color: t.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TranzfaGradientCard(
              radius: 18,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PAYMENT HANDLE & NUBAN',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.78),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$tag • $nuban',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: nuban));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('NUBAN copied')),
                      );
                    },
                    icon: const Icon(Iconsax.copy, color: Colors.white, size: 18),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Request Amount (₦ NGN)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              decoration: const InputDecoration(labelText: 'Payment Note'),
            ),
            const SizedBox(height: 16),
            TranzfaPrimaryButton(
              label: 'Copy & Share Request Link',
              iconName: 'share',
              onPressed: () {
                Clipboard.setData(
                  ClipboardData(
                    text:
                        'Pay ${bank.userFullName} $_currency $amount via Tranzfa ($nuban) or $link\nNote: ${_noteController.text.trim()}',
                  ),
                );
                Navigator.of(context).maybePop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Payment request link & NUBAN copied!'),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
