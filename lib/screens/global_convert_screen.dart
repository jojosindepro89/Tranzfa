import 'dart:async';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/banking_service.dart';
import '../models/banking_models.dart';

class GlobalConvertScreen extends StatefulWidget {
  const GlobalConvertScreen({super.key});

  @override
  State<GlobalConvertScreen> createState() => _GlobalConvertScreenState();
}

class _GlobalConvertScreenState extends State<GlobalConvertScreen> {
  String _sourceCurrency = 'USD';
  String _destCurrency = 'USDC';
  final TextEditingController _amountController = TextEditingController(text: '1000');

  FxQuoteItem? _currentQuote;
  bool _isLoadingQuote = false;
  int _secondsRemaining = 60;
  Timer? _countdownTimer;

  static const green = Color(0xFF00C88C);

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _amountController.dispose();
    super.dispose();
  }

  void _startTimer() {
    _countdownTimer?.cancel();
    _secondsRemaining = 60;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 1) {
        setState(() => _secondsRemaining--);
      } else {
        timer.cancel();
        setState(() {
          _secondsRemaining = 0;
          _currentQuote = null;
        });
      }
    });
  }

  Future<void> _fetchQuote() async {
    final bankService = Provider.of<BankingService>(context, listen: false);
    final amt = double.tryParse(_amountController.text.trim()) ?? 0.0;
    if (amt <= 0) return;

    setState(() => _isLoadingQuote = true);
    final quote = await bankService.requestFxQuote(
      sourceCurrency: _sourceCurrency,
      destinationCurrency: _destCurrency,
      amount: amt,
    );

    setState(() {
      _isLoadingQuote = false;
      _currentQuote = quote;
    });

    if (quote != null) {
      _startTimer();
    }
  }

  Future<void> _executeConversion() async {
    if (_currentQuote == null || _secondsRemaining <= 0) return;
    final bankService = Provider.of<BankingService>(context, listen: false);

    final ok = await bankService.executeFxConversion(_currentQuote!.quoteId);

    _countdownTimer?.cancel();
    setState(() {
      _currentQuote = null;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok ? 'FX Conversion Executed Successfully!' : 'Conversion failed or quote expired.'),
        backgroundColor: ok ? green : Colors.redAccent,
        behavior: SnackBarBehavior.floating,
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isDark ? const Color(0xFF040D0A) : const Color(0xFFF0F4F2);
    final cardBg = isDark ? const Color(0xFF0A1E17) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0B1F17);
    final subtextColor = isDark ? const Color(0xFF7A9489) : const Color(0xFF6B7E76);
    final borderColor = isDark ? const Color(0xFF14382B) : const Color(0xFFE0ECE6);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Real-Time FX Quote Engine', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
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
              // INPUT CONTAINER
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    // YOU PAY
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('YOU PAY', style: TextStyle(color: subtextColor, fontSize: 11, fontWeight: FontWeight.bold)),
                        DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _sourceCurrency,
                            dropdownColor: cardBg,
                            style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
                            items: ['USD', 'USDC', 'USDT', 'USDe', 'NGN'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                            onChanged: (v) {
                              if (v != null) setState(() { _sourceCurrency = v; _currentQuote = null; });
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: TextStyle(color: textColor, fontSize: 24, fontWeight: FontWeight.w900),
                      decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                      onChanged: (v) => setState(() => _currentQuote = null),
                    ),
                    const Divider(height: 24),

                    // SWAP ICON
                    IconButton(
                      icon: const Icon(Iconsax.repeat, color: green, size: 24),
                      onPressed: () {
                        setState(() {
                          final temp = _sourceCurrency;
                          _sourceCurrency = _destCurrency;
                          _destCurrency = temp;
                          _currentQuote = null;
                        });
                      },
                    ),

                    const Divider(height: 24),

                    // YOU RECEIVE
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('YOU RECEIVE (ESTIMATED)', style: TextStyle(color: subtextColor, fontSize: 11, fontWeight: FontWeight.bold)),
                        DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _destCurrency,
                            dropdownColor: cardBg,
                            style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
                            items: ['USD', 'USDC', 'USDT', 'USDe', 'NGN'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                            onChanged: (v) {
                              if (v != null) setState(() { _destCurrency = v; _currentQuote = null; });
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _currentQuote != null ? _formatAmount(_currentQuote!.destinationAmount) : '1,000.00',
                      style: TextStyle(color: _currentQuote != null ? green : textColor, fontSize: 24, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // GET QUOTE BUTTON
              if (_currentQuote == null) ...[
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _isLoadingQuote ? null : _fetchQuote,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: green,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                    ),
                    icon: _isLoadingQuote
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                        : const Icon(Iconsax.flash_1, size: 18),
                    label: Text(_isLoadingQuote ? 'Calculating Rate & Fee...' : 'Lock Guaranteed Rate Quote', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  ),
                ),
              ] else ...[
                // LOCKED QUOTE BREAKDOWN CARD
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F241C) : const Color(0xFFE2EDE8),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: green.withOpacity(0.5), width: 1.5),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: const [
                              Icon(Iconsax.timer, color: green, size: 18),
                              SizedBox(width: 6),
                              Text('Quote Locked', style: TextStyle(color: green, fontWeight: FontWeight.bold, fontSize: 14)),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(12)),
                            child: Text(
                              '${_secondsRemaining}s remaining',
                              style: const TextStyle(color: green, fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _quoteRow('Guaranteed Exchange Rate:', '1 $_sourceCurrency = ${_currentQuote!.exchangeRate} $_destCurrency', textColor, subtextColor),
                      const Divider(height: 20),
                      _quoteRow('Tranzfa Conversion Fee:', '\$${_currentQuote!.fee.toStringAsFixed(2)}', textColor, subtextColor),
                      const Divider(height: 20),
                      _quoteRow('Net Amount Received:', '${_formatAmount(_currentQuote!.destinationAmount)} $_destCurrency', green, subtextColor, isBold: true),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // EXECUTE BUTTON
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _executeConversion,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: green,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                    ),
                    icon: const Icon(Iconsax.check, size: 20),
                    label: const Text('Execute Conversion Now', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ),
              ],

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quoteRow(String label, String val, Color textColor, Color subtextColor, {bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: subtextColor, fontSize: 12)),
        Text(val, style: TextStyle(color: textColor, fontSize: isBold ? 14 : 12, fontWeight: isBold ? FontWeight.bold : FontWeight.w600)),
      ],
    );
  }
}
