import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../models/BankingModels.dart';
import '../services/BankingService.dart';
import '../widgets/TranzfaUi.dart';

class FxSwapModal extends StatefulWidget {
  const FxSwapModal({super.key});

  @override
  State<FxSwapModal> createState() => _FxSwapModalState();
}

class _FxSwapModalState extends State<FxSwapModal> {
  String _fromCurrency = 'NGN';
  String _toCurrency = 'USD';
  final TextEditingController _amountController =
      TextEditingController(text: '100000');
  FxQuoteItem? _activeQuote;
  bool _isQuoting = false;
  bool _isExecuting = false;

  static const _currencies = ['NGN', 'USD', 'EUR', 'GBP', 'USDC', 'USDT'];

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _fetchQuote() async {
    final amount =
        double.tryParse(_amountController.text.replaceAll(',', '').trim()) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter an amount to convert.')),
      );
      return;
    }
    if (_fromCurrency == _toCurrency) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose two different currencies.')),
      );
      return;
    }

    setState(() => _isQuoting = true);
    final bank = Provider.of<BankingService>(context, listen: false);
    final quote = await bank.requestFxQuote(
      sourceCurrency: _fromCurrency,
      destinationCurrency: _toCurrency,
      amount: amount,
    );
    if (!mounted) return;
    setState(() {
      _isQuoting = false;
      _activeQuote = quote;
    });
    if (quote == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Live FX quotes require demo login or connected server.'),
        ),
      );
    }
  }

  Future<void> _executeSwap() async {
    if (_isExecuting) return;
    if (_activeQuote == null) {
      await _fetchQuote();
      if (_activeQuote == null || !mounted) return;
    }
    final enteredPin = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => TranzfaTextControllerScope(
        builder: (_, pinController) => AlertDialog(
          title: const Text('Authorize FX Conversion'),
          content: TextField(
            controller: pinController,
            autofocus: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 4,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onSubmitted: (val) => Navigator.pop(ctx, val.trim()),
            decoration: const InputDecoration(
              labelText: '4-Digit Transaction PIN',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, pinController.text.trim()),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || enteredPin == null || enteredPin.length != 4) return;

    setState(() => _isExecuting = true);
    final bank = Provider.of<BankingService>(context, listen: false);
    final ok = await bank.executeFxConversion(
      _activeQuote!.quoteId,
      pin: enteredPin,
    );
    if (!mounted) return;
    setState(() => _isExecuting = false);
    if (ok) {
      Navigator.of(context).maybePop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Converted ${_activeQuote!.sourceAmount.toStringAsFixed(2)} $_fromCurrency to ${_activeQuote!.destinationAmount.toStringAsFixed(2)} $_toCurrency.',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            bank.pinRateLimiter.isLocked
                ? 'PIN locked. Try again in ${bank.pinRateLimiter.remainingCooldown().inSeconds}s.'
                : 'FX conversion failed. Check your PIN and $_fromCurrency balance.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bank = Provider.of<BankingService>(context);
    final amount =
        double.tryParse(_amountController.text.replaceAll(',', '').trim()) ?? 0;
    final rate = bank.getExchangeRate(_fromCurrency, _toCurrency);
    final previewDest = _activeQuote?.destinationAmount ?? (amount * rate);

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
                    'Tranzfa FX Swap',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
            TranzfaSurfaceCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'From Currency & Amount',
                    style: TextStyle(color: t.textMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      SizedBox(
                        width: 112,
                        child: DropdownButtonFormField<String>(
                          value: _fromCurrency,
                          isExpanded: true,
                          dropdownColor: t.card,
                          items: _currencies
                              .map((c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(c),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() {
                                _fromCurrency = v;
                                _activeQuote = null;
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _amountController,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() => _activeQuote = null),
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: const InputDecoration(hintText: '0.00'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  setState(() {
                    final tmp = _fromCurrency;
                    _fromCurrency = _toCurrency;
                    _toCurrency = tmp;
                    _activeQuote = null;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: t.tileDecoration(radius: 14),
                  child: Icon(Iconsax.arrow_swap_horizontal,
                      color: t.textAccent, size: 20),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TranzfaSurfaceCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'To Currency (Estimated)',
                    style: TextStyle(color: t.textMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      SizedBox(
                        width: 112,
                        child: DropdownButtonFormField<String>(
                          value: _toCurrency,
                          isExpanded: true,
                          dropdownColor: t.card,
                          items: _currencies
                              .map((c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(c),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() {
                                _toCurrency = v;
                                _activeQuote = null;
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            '${previewDest.toStringAsFixed(2)} $_toCurrency',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: t.textAccent,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '1 $_fromCurrency = ${rate.toStringAsFixed(4)} $_toCurrency',
                    style: TextStyle(color: t.textMuted, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TranzfaSecondaryButton(
                    label: _isQuoting ? 'Quoting...' : 'Lock Quote',
                    height: 48,
                    onPressed: _isQuoting ? null : _fetchQuote,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TranzfaPrimaryButton(
                    label: 'Convert Now',
                    height: 48,
                    isLoading: _isExecuting,
                    onPressed: _executeSwap,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
