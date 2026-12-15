import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../models/BankingModels.dart';
import '../services/ApiService.dart';
import '../services/BankingService.dart';
import '../widgets/TranzfaUi.dart';
import 'TransactionReceiptScreen.dart';

class LifestyleCollectionsScreen extends StatefulWidget {
  const LifestyleCollectionsScreen({super.key});

  @override
  State<LifestyleCollectionsScreen> createState() =>
      _LifestyleCollectionsScreenState();
}

class _LifestyleCollectionsScreenState
    extends State<LifestyleCollectionsScreen> {
  int _selectedGroup = 0;

  static const _groups = [
    ('GOV_TAX', 'Gov & Taxes', 'Remita RRR, LIRS, Customs & FIRS', Iconsax.building),
    ('EDUCATION', 'Education', 'JAMB, WAEC PIN, University Tuition', Iconsax.book),
    ('TRAVEL', 'Travel & Flights', 'Local Airlines, Hotels & Visas', Iconsax.airplane),
    ('ENTERTAINMENT', 'Entertainment', 'Cinema Tickets, eVouchers & Gaming', Iconsax.ticket),
  ];

  static const _billers = {
    0: [
      ('REMITA_RRR', 'Remita (RRR Invoice)'),
      ('LIRS_TAX', 'Lagos State LIRS Tax'),
      ('FIRS_TAXPRO', 'FIRS TaxPro-Max'),
    ],
    1: [
      ('UNILAG_TUITION', 'UNILAG Tuition Portal'),
      ('WAEC_PIN', 'WAEC Result Checker PIN'),
      ('JAMB_EPIN', 'JAMB e-PIN'),
    ],
    2: [
      ('AIR_PEACE', 'Air Peace Booking'),
      ('IBOM_AIR', 'Ibom Air Booking'),
      ('LAGOS_TOLL', 'Lagos Airport Toll'),
    ],
    3: [
      ('FILMHOUSE', 'Filmhouse Cinema eVoucher'),
      ('NAIRABOX', 'Eventbrite / Nairabox'),
      ('SPORTS_WALLET', 'Sports Wallet Top-up'),
    ],
  };

  final TextEditingController _refController = TextEditingController();
  final TextEditingController _amountController =
      TextEditingController(text: '5000');
  int _selectedBillerIndex = 0;
  bool _submitting = false;
  bool _verifyingRef = false;
  String? _verifiedPayerName;

  @override
  void dispose() {
    _refController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _verifyReference() async {
    final billerList = _billers[_selectedGroup]!;
    final biller = billerList[_selectedBillerIndex.clamp(0, billerList.length - 1)];
    final refInput = _refController.text.trim();
    if (refInput.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid RRR or reference (min 4 characters).'),
        ),
      );
      return;
    }
    setState(() {
      _verifyingRef = true;
      _verifiedPayerName = null;
    });
    final res = await ApiService.validateCollectionReference(
      groupCode: _groups[_selectedGroup].$1,
      billerCode: biller.$1,
      reference: refInput,
    );
    if (!mounted) return;
    setState(() {
      _verifyingRef = false;
      if (res['valid'] == true) {
        _verifiedPayerName = res['customerName']?.toString() ?? 'Verified Payer';
        final serverAmt = (res['amount'] as num?)?.toDouble();
        if (serverAmt != null && serverAmt > 0) {
          _amountController.text = serverAmt.toStringAsFixed(0);
        }
      }
    });
    if (res['valid'] != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message']?.toString() ?? 'Could not validate reference.'),
        ),
      );
    }
  }

  Future<void> _payCollection() async {
    final billerList = _billers[_selectedGroup]!;
    final biller = billerList[_selectedBillerIndex.clamp(0, billerList.length - 1)];
    final group = _groups[_selectedGroup];
    final refInput = _refController.text.trim();
    final amount =
        double.tryParse(_amountController.text.replaceAll(',', '').trim()) ?? 0;

    if (refInput.isEmpty || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid customer reference / RRR and amount.'),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    final bankService = Provider.of<BankingService>(context, listen: false);
    String txRef = '';
    String? failMessage;
    String feeText = '₦100.00';

    if (ApiService.hasLiveSession) {
      final apiRes = await ApiService.payCollection(
        groupCode: group.$1,
        billerCode: biller.$1,
        billerName: biller.$2,
        reference: refInput,
        amount: amount,
        customerName: _verifiedPayerName,
      );
      if (!mounted) return;
      if (apiRes['success'] == true) {
        txRef = apiRes['reference']?.toString() ?? 'COL-TX';
        final token = apiRes['receiptToken']?.toString();
        final serverFee = (apiRes['fee'] as num?)?.toDouble() ?? 100.0;
        feeText = '₦${serverFee.toStringAsFixed(2)}';
        bankService.recordCollectionPayment(
          reference: txRef,
          billerName: token != null ? '${biller.$2} • $token' : biller.$2,
          groupName: group.$2,
          payerReference: refInput,
          amount: amount,
          fee: serverFee,
        );
      } else {
        failMessage = apiRes['message']?.toString() ?? 'Collection payment failed.';
      }
    } else {
      final res = await bankService.executeTranzfaTransfer(
        rail: RailType.interbankNip,
        accountNumber: '0099887766',
        bankCode: 'COL',
        bankName: group.$2,
        recipientName: '${biller.$2} ($refInput)',
        amount: amount,
        narration: 'Collection $refInput',
      );
      if (!mounted) return;
      if (res.success) {
        txRef = res.reference;
      } else {
        failMessage = res.message;
      }
    }

    setState(() => _submitting = false);

    if (failMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failMessage)),
      );
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => TransactionReceiptScreen(
          recipientName: biller.$2,
          bankName: '${group.$2} • $refInput',
          amount: amount,
          transactionRef: txRef,
          dateTimeText: DateTime.now().toString().substring(0, 16),
          transactionFee: feeText,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final billers = _billers[_selectedGroup]!;

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              const TranzfaBackHeader(title: 'Collections & Lifestyle'),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 1.55,
                        ),
                        itemCount: _groups.length,
                        itemBuilder: (context, idx) {
                          final g = _groups[idx];
                          final active = idx == _selectedGroup;
                          return TranzfaSurfaceCard(
                            highlighted: active,
                            padding: const EdgeInsets.all(14),
                            onTap: () => setState(() {
                              _selectedGroup = idx;
                              _selectedBillerIndex = 0;
                              _verifiedPayerName = null;
                            }),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Icon(
                                  g.$4,
                                  color: active ? Colors.white : t.textAccent,
                                  size: 20,
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      g.$2,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: active
                                            ? Colors.white
                                            : t.textPrimary,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      g.$3,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: active
                                            ? Colors.white.withValues(alpha: 0.78)
                                            : t.textMuted,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 18),
                      TranzfaSurfaceCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Select Biller / Institution',
                              style: TextStyle(color: t.textMuted, fontSize: 12),
                            ),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<int>(
                              value: _selectedBillerIndex.clamp(
                                0,
                                billers.length - 1,
                              ),
                              isExpanded: true,
                              dropdownColor: t.card,
                              items: List.generate(
                                billers.length,
                                (i) => DropdownMenuItem(
                                  value: i,
                                  child: Text(
                                    billers[i].$2,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() {
                                    _selectedBillerIndex = v;
                                    _verifiedPayerName = null;
                                  });
                                }
                              },
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Invoice / RRR / Student or Customer ID',
                              style: TextStyle(color: t.textMuted, fontSize: 12),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _refController,
                                    style: TextStyle(
                                      color: t.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    decoration: const InputDecoration(
                                      hintText: 'Enter RRR or customer reference',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  height: 48,
                                  child: OutlinedButton(
                                    onPressed: _verifyingRef ? null : _verifyReference,
                                    child: _verifyingRef
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(strokeWidth: 2),
                                          )
                                        : const Text('Verify'),
                                  ),
                                ),
                              ],
                            ),
                            if (_verifiedPayerName != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Verified: $_verifiedPayerName',
                                style: TextStyle(
                                  color: t.jade,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Text(
                              'Amount (₦)',
                              style: TextStyle(color: t.textMuted, fontSize: 12),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _amountController,
                              keyboardType: TextInputType.number,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                              decoration: const InputDecoration(
                                prefixText: '₦ ',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      TranzfaPrimaryButton(
                        label: 'Complete Payment',
                        isLoading: _submitting,
                        onPressed: _payCollection,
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
