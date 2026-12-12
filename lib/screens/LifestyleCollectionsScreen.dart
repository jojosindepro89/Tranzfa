import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../models/BankingModels.dart';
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
    ('Gov & Taxes', 'Remita RRR, LIRS, Customs & FIRS', Iconsax.building),
    ('Education', 'JAMB, WAEC PIN, University Tuition', Iconsax.book),
    ('Travel & Flights', 'Local Airlines, Hotels & Visas', Iconsax.airplane),
    ('Entertainment', 'Cinema Tickets, eVouchers & Gaming', Iconsax.ticket),
  ];

  static const _billers = {
    0: ['Remita (RRR Invoice)', 'Lagos State LIRS Tax', 'FIRS TaxPro-Max'],
    1: ['UNILAG Tuition Portal', 'WAEC Result Checker PIN', 'JAMB e-PIN'],
    2: ['Air Peace Booking', 'Ibom Air Booking', 'Lagos Airport Toll'],
    3: ['Filmhouse Cinema eVoucher', 'Eventbrite / Nairabox', 'Sports Wallet Top-up'],
  };

  final TextEditingController _refController = TextEditingController();
  final TextEditingController _amountController =
      TextEditingController(text: '5000');
  int _selectedBillerIndex = 0;
  bool _submitting = false;

  @override
  void dispose() {
    _refController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _payCollection() async {
    final billerList = _billers[_selectedGroup]!;
    final biller = billerList[_selectedBillerIndex.clamp(0, billerList.length - 1)];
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
    final res = await bankService.executeTranzfaTransfer(
      rail: RailType.interbankNip,
      accountNumber: '0099887766',
      bankCode: 'COL',
      bankName: _groups[_selectedGroup].$1,
      recipientName: '$biller ($refInput)',
      amount: amount,
      narration: 'Collection $refInput',
    );
    if (!mounted) return;
    setState(() => _submitting = false);

    if (!res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.message)),
      );
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => TransactionReceiptScreen(
          recipientName: biller,
          bankName: '${_groups[_selectedGroup].$1} • $refInput',
          amount: amount,
          transactionRef: res.reference,
          dateTimeText: DateTime.now().toString().substring(0, 16),
          transactionFee: '₦100.00',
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
                            }),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Icon(
                                  g.$3,
                                  color: active ? Colors.white : t.textAccent,
                                  size: 20,
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      g.$1,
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
                                      g.$2,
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
                                    billers[i],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _selectedBillerIndex = v);
                                }
                              },
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Invoice / RRR / Student or Customer ID',
                              style: TextStyle(color: t.textMuted, fontSize: 12),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _refController,
                              style: TextStyle(
                                color: t.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: const InputDecoration(
                                hintText: 'Enter RRR or customer reference',
                              ),
                            ),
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
