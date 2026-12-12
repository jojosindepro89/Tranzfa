import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/BankingService.dart';
import '../widgets/TranzfaUi.dart';
import 'TransactionReceiptScreen.dart';

class NqrPaymentScreen extends StatefulWidget {
  const NqrPaymentScreen({super.key});

  @override
  State<NqrPaymentScreen> createState() => _NqrPaymentScreenState();
}

class _NqrPaymentScreenState extends State<NqrPaymentScreen> {
  int _tabIndex = 0; // 0: Scan & Pay, 1: My NQR Code
  final TextEditingController _merchantCodeController =
      TextEditingController(text: 'NQR-LAG-88412');
  final TextEditingController _merchantNameController =
      TextEditingController(text: 'Eko Supermarket VI');
  final TextEditingController _amountController =
      TextEditingController(text: '12500');
  bool _isProcessing = false;

  String _formatNaira(double amount) {
    final parts = amount.toStringAsFixed(2).split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '₦$intPart.${parts[1]}';
  }

  @override
  void dispose() {
    _merchantCodeController.dispose();
    _merchantNameController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submitNqrPayment() async {
    final code = _merchantCodeController.text.trim();
    final merchant = _merchantNameController.text.trim();
    final amount = double.tryParse(_amountController.text.replaceAll(',', '').trim()) ?? 0;
    if (code.isEmpty || merchant.isEmpty || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid NQR merchant code, name, and amount.'),
        ),
      );
      return;
    }

    setState(() => _isProcessing = true);
    final bankService = Provider.of<BankingService>(context, listen: false);
    final ok = await bankService.executeNqrPayment(
      merchantName: merchant,
      merchantCode: code,
      amount: amount,
    );
    if (!mounted) return;
    setState(() => _isProcessing = false);

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to complete NQR payment right now. Check balance or sign in again.',
          ),
        ),
      );
      return;
    }

    final ref = 'NQR-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}';
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => TransactionReceiptScreen(
          recipientName: merchant,
          bankName: 'NQR Scan & Pay • $code',
          amount: amount,
          transactionRef: ref,
          dateTimeText: DateTime.now().toString().substring(0, 16),
          transactionFee: '₦0.00',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final primaryAcc = bankService.activeAccount;
    final myNuban = primaryAcc.accountNumber.isNotEmpty
        ? primaryAcc.accountNumber
        : '2048591823';
    final nqrTag = 'NQR-$myNuban';

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              const TranzfaBackHeader(title: 'NQR Scan & Pay'),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                child: TranzfaSegmentedTabs(
                  tabs: const ['Scan & Pay', 'Receive NQR'],
                  selectedIndex: _tabIndex,
                  onChanged: (idx) => setState(() => _tabIndex = idx),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                  child: _tabIndex == 0
                      ? _buildScanAndPayTab(t)
                      : _buildReceiveNqrTab(t, bankService, myNuban, nqrTag),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScanAndPayTab(TranzfaTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TranzfaGradientCard(
          radius: 22,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.3),
                    width: 1.4,
                  ),
                ),
                child: const Icon(
                  Iconsax.scan_barcode,
                  color: Colors.white,
                  size: 42,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Nigeria Quick Response (NQR)',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: Colors.white,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Pay merchants and peers instantly without typing bank account details.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        TranzfaSurfaceCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Merchant NQR Code',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _merchantCodeController,
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                decoration: const InputDecoration(hintText: 'NQR-XXX-XXXXX'),
              ),
              const SizedBox(height: 14),
              Text(
                'Merchant / Recipient Name',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _merchantNameController,
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                decoration: const InputDecoration(hintText: 'Merchant name'),
              ),
              const SizedBox(height: 14),
              Text(
                'Amount (₦)',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
                decoration: const InputDecoration(
                  prefixText: '₦ ',
                  hintText: '0.00',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        TranzfaPrimaryButton(
          label: 'Pay via NQR',
          isLoading: _isProcessing,
          onPressed: _submitNqrPayment,
        ),
      ],
    );
  }

  Widget _buildReceiveNqrTab(
    TranzfaTokens t,
    BankingService bankService,
    String myNuban,
    String nqrTag,
  ) {
    final holder = bankService.userFullName.isNotEmpty
        ? bankService.userFullName
        : 'Tranzfa Account';
    return Column(
      children: [
        TranzfaSurfaceCard(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              Text(
                holder,
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${bankService.activeAccount.name} • $myNuban',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textAccent,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                width: 196,
                height: 196,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: CustomPaint(
                  painter: _NqrMatrixPainter(seed: myNuban.hashCode),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'NQR ID: $nqrTag',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Daily NQR receiving limit: ${_formatNaira(bankService.dailyTransferLimit)}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        TranzfaPrimaryButton(
          label: 'Copy NQR Payment Code',
          iconName: 'share',
          onPressed: () {
            Clipboard.setData(ClipboardData(text: nqrTag));
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('$nqrTag copied to clipboard')),
            );
          },
        ),
      ],
    );
  }
}

class _NqrMatrixPainter extends CustomPainter {
  final int seed;

  const _NqrMatrixPainter({required this.seed});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF020B20);
    const grid = 15;
    final cell = size.width / grid;
    final rnd = Random(seed);

    void drawFinder(int r0, int c0) {
      canvas.drawRect(
        Rect.fromLTWH(c0 * cell, r0 * cell, 5 * cell, 5 * cell),
        paint,
      );
      canvas.drawRect(
        Rect.fromLTWH((c0 + 1) * cell, (r0 + 1) * cell, 3 * cell, 3 * cell),
        Paint()..color = Colors.white,
      );
      canvas.drawRect(
        Rect.fromLTWH((c0 + 1.8) * cell, (r0 + 1.8) * cell, 1.4 * cell, 1.4 * cell),
        paint,
      );
    }

    drawFinder(0, 0);
    drawFinder(0, grid - 5);
    drawFinder(grid - 5, 0);

    for (var r = 0; r < grid; r++) {
      for (var c = 0; c < grid; c++) {
        final inFinder =
            (r < 6 && c < 6) || (r < 6 && c >= grid - 6) || (r >= grid - 6 && c < 6);
        if (!inFinder && rnd.nextBool()) {
          canvas.drawRect(
            Rect.fromLTWH(c * cell + 0.5, r * cell + 0.5, cell - 1, cell - 1),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _NqrMatrixPainter oldDelegate) =>
      oldDelegate.seed != seed;
}
