import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/BankingService.dart';
import '../widgets/TranzfaUi.dart';

class CardlessWithdrawalScreen extends StatefulWidget {
  const CardlessWithdrawalScreen({super.key});

  @override
  State<CardlessWithdrawalScreen> createState() =>
      _CardlessWithdrawalScreenState();
}

class _CardlessWithdrawalScreenState extends State<CardlessWithdrawalScreen> {
  String _channel = 'ATM';
  int _selectedPreset = 10000;
  final TextEditingController _amountController =
      TextEditingController(text: '10000');
  final TextEditingController _cashoutPinController = TextEditingController();

  static const List<int> _presets = [2000, 5000, 10000, 20000, 40000, 100000];

  String _formatNaira(double amount) {
    final parts = amount.toStringAsFixed(0);
    final intPart = parts.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '₦$intPart';
  }

  @override
  void dispose() {
    _amountController.dispose();
    _cashoutPinController.dispose();
    super.dispose();
  }

  void _generatePaycode() {
    final bankService = Provider.of<BankingService>(context, listen: false);
    final amount =
        double.tryParse(_amountController.text.replaceAll(',', '').trim()) ?? 0;
    final cashoutPin = _cashoutPinController.text.trim();

    if (amount < 1000 || amount > 100000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cardless limit is between ₦1,000 and ₦100,000.'),
        ),
      );
      return;
    }
    if (cashoutPin.length != 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Set a 4-digit temporary cashout PIN.'),
        ),
      );
      return;
    }

    final item = bankService.generateCardlessPaycode(
      amount: amount,
      channel: _channel,
      cashoutPin: cashoutPin,
    );

    if (item == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Cardless paycode generation is unavailable offline or balance is insufficient.',
          ),
        ),
      );
      return;
    }

    _cashoutPinController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Paycode ${item.paycode} generated for $_channel withdrawal.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final paycodes = bankService.cardlessPaycodes;

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              const TranzfaBackHeader(title: 'Cardless withdrawal'),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TranzfaGradientCard(
                        radius: 22,
                        padding: const EdgeInsets.all(18),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Iconsax.money_send,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'ATM & Agent Cashout',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Withdraw cash at any Tranzfa ATM or agent without your physical debit card.',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: Colors.white.withValues(alpha: 0.8),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      TranzfaSegmentedTabs(
                        tabs: const ['ATM Cashout', 'Agent POS'],
                        selectedIndex: _channel == 'ATM' ? 0 : 1,
                        onChanged: (idx) => setState(
                          () => _channel = idx == 0 ? 'ATM' : 'Agent',
                        ),
                      ),
                      const SizedBox(height: 16),
                      TranzfaSurfaceCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Withdrawal Amount',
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
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                              decoration: const InputDecoration(
                                prefixText: '₦ ',
                                hintText: '10000',
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _presets.map((amt) {
                                final active = _selectedPreset == amt;
                                return GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _selectedPreset = amt;
                                      _amountController.text = amt.toString();
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: active
                                        ? BoxDecoration(
                                            gradient: t.brandButtonGradient,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          )
                                        : t.tileDecoration(radius: 10),
                                    child: Text(
                                      _formatNaira(amt.toDouble()),
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: active
                                            ? Colors.white
                                            : t.textPrimary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Temporary Cashout PIN (4 digits)',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _cashoutPinController,
                              keyboardType: TextInputType.number,
                              obscureText: true,
                              maxLength: 4,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textPrimary,
                                fontSize: 18,
                                letterSpacing: 6,
                                fontWeight: FontWeight.w700,
                              ),
                              decoration: const InputDecoration(
                                counterText: '',
                                hintText: '••••',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      TranzfaPrimaryButton(
                        label: 'Generate Paycode',
                        onPressed: _generatePaycode,
                      ),
                      if (paycodes.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Text(
                          'ACTIVE PAYCODES',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: t.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...paycodes.map((item) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: TranzfaSurfaceCard(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.paycode,
                                            style: TextStyle(
                                              fontFamily: 'Inter',
                                              color: t.textAccent,
                                              fontSize: 19,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 1.2,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${_formatNaira(item.amount)} • ${item.channel} • Expires in 30 mins',
                                            style: TextStyle(
                                              fontFamily: 'Inter',
                                              color: t.textMuted,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Copy Paycode',
                                      onPressed: () {
                                        Clipboard.setData(
                                          ClipboardData(text: item.paycode),
                                        );
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text('Paycode copied'),
                                          ),
                                        );
                                      },
                                      icon: Icon(
                                        Iconsax.copy,
                                        size: 18,
                                        color: t.textAccent,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )),
                      ],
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
