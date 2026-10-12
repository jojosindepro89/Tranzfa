import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/banking_service.dart';
import '../models/banking_models.dart';

class TranzfaPrivateVaultScreen extends StatefulWidget {
  const TranzfaPrivateVaultScreen({super.key});

  @override
  State<TranzfaPrivateVaultScreen> createState() => _TranzfaPrivateVaultScreenState();
}

class _TranzfaPrivateVaultScreenState extends State<TranzfaPrivateVaultScreen> {
  bool _isUnlocked = false;
  final List<String> _enteredPin = [];
  bool _pinError = false;

  static const green = Color(0xFF00C88C);

  void _onKeyPress(String digit, String targetPin) {
    if (_enteredPin.length < 4) {
      setState(() {
        _enteredPin.add(digit);
        _pinError = false;
      });

      if (_enteredPin.length == 4) {
        if (_enteredPin.join() == targetPin) {
          setState(() {
            _isUnlocked = true;
            _enteredPin.clear();
          });
        } else {
          setState(() {
            _pinError = true;
          });
          Future.delayed(const Duration(milliseconds: 400), () {
            if (mounted) {
              setState(() {
                _enteredPin.clear();
              });
            }
          });
        }
      }
    }
  }

  void _onKeyDelete() {
    if (_enteredPin.isNotEmpty) {
      setState(() {
        _enteredPin.removeLast();
        _pinError = false;
      });
    }
  }

  String _formatAmount(double amount) {
    final parts = amount.toStringAsFixed(2).split('.');
    final integerPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    return '$integerPart.${parts[1]}';
  }

  void _showDepositModal(BuildContext context, String vaultId, String vaultTitle) {
    final amountController = TextEditingController();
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
                'Transfer to $vaultTitle',
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Move funds from main balance into confidential vault',
                style: TextStyle(color: isDark ? const Color(0xFF7A9489) : Colors.grey[600], fontSize: 12),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: amountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: TextStyle(color: isDark ? Colors.white : Colors.black, fontSize: 20, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  labelText: 'Amount (₦)',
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
                  onPressed: () {
                    final amt = double.tryParse(amountController.text.trim()) ?? 0.0;
                    if (amt <= 0) return;
                    final ok = bankService.depositToPrivateVault(vaultId, amt);
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(ok ? 'Deposited ₦${_formatAmount(amt)} to vault' : 'Insufficient main balance'),
                        backgroundColor: ok ? green : Colors.redAccent,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                  ),
                  child: const Text('Confirm Deposit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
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

    final security = bankService.tranzfaSecurity;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: green.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Iconsax.security_safe, color: green, size: 20),
            ),
            const SizedBox(width: 10),
            const Text(
              'Tranzfa Private Vault',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ],
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: textColor, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_isUnlocked)
            IconButton(
              icon: const Icon(Iconsax.lock, color: Colors.orangeAccent, size: 20),
              onPressed: () {
                setState(() {
                  _isUnlocked = false;
                  _enteredPin.clear();
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Tranzfa Private Vault Locked'),
                    duration: Duration(seconds: 1),
                  ),
                );
              },
            ),
        ],
      ),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: _isUnlocked
              ? _buildUnlockedView(bankService, cardBg, textColor, subtextColor, borderColor)
              : _buildPinLockView(security.vaultPin, cardBg, textColor, subtextColor, borderColor),
        ),
      ),
    );
  }

  Widget _buildPinLockView(
    String targetPin,
    Color cardBg,
    Color textColor,
    Color subtextColor,
    Color borderColor,
  ) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: green.withOpacity(0.12),
                shape: BoxShape.circle,
                border: Border.all(color: green.withOpacity(0.4), width: 2),
              ),
              child: const Icon(Iconsax.security_user, color: green, size: 40),
            ),
            const SizedBox(height: 24),
            Text(
              'TRANZFA PRIVATE VAULT',
              style: TextStyle(
                color: textColor,
                fontSize: 22,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Enter your 4-digit security PIN to access off-the-grid confidential assets & Anti-Fraud controls.',
              textAlign: TextAlign.center,
              style: TextStyle(color: subtextColor, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 32),

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(4, (index) {
                final filled = index < _enteredPin.length;
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _pinError
                        ? Colors.redAccent
                        : (filled ? green : subtextColor.withOpacity(0.3)),
                    boxShadow: filled && !_pinError
                        ? [BoxShadow(color: green.withOpacity(0.6), blurRadius: 8)]
                        : [],
                  ),
                );
              }),
            ),

            if (_pinError) ...[
              const SizedBox(height: 12),
              const Text(
                'Incorrect PIN. Try default "1234"',
                style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ],

            const SizedBox(height: 40),

            Container(
              constraints: const BoxConstraints(maxWidth: 280),
              child: GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 3,
                childAspectRatio: 1.3,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                children: [
                  for (var i = 1; i <= 9; i++) _buildKeyPadButton('$i', targetPin, textColor, cardBg, borderColor),
                  const SizedBox.shrink(),
                  _buildKeyPadButton('0', targetPin, textColor, cardBg, borderColor),
                  IconButton(
                    onPressed: _onKeyDelete,
                    icon: Icon(Icons.backspace_outlined, color: textColor, size: 22),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKeyPadButton(
    String digit,
    String targetPin,
    Color textColor,
    Color cardBg,
    Color borderColor,
  ) {
    return InkWell(
      onTap: () => _onKeyPress(digit, targetPin),
      borderRadius: BorderRadius.circular(30),
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          shape: BoxShape.circle,
          border: Border.all(color: borderColor),
        ),
        child: Center(
          child: Text(
            digit,
            style: TextStyle(color: textColor, fontSize: 22, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _buildUnlockedView(
    BankingService bankService,
    Color cardBg,
    Color textColor,
    Color subtextColor,
    Color borderColor,
  ) {
    final security = bankService.tranzfaSecurity;
    final vaults = bankService.tranzfaPrivateVaults;
    final totalVaultNgn = bankService.totalPrivateVaultBalanceNgn;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // TOTAL VAULT HERO CARD
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0B3A2A), Color(0xFF041B13)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: green.withOpacity(0.5), width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: green.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'OFF-THE-GRID VAULT',
                        style: TextStyle(
                          color: green,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    const Icon(Iconsax.shield_tick, color: green, size: 22),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Total Confidential Balance',
                  style: TextStyle(color: Color(0xFF7A9489), fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  '₦${_formatAmount(totalVaultNgn)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Hidden from main account ledger & public balance views',
                  style: TextStyle(color: Color(0xFF00C88C), fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // ANTI-FRAUD SCREEN SHIELD CONTROLS
          Text(
            'Anti-Fraud Shield Controls',
            style: TextStyle(
              color: textColor,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: green,
                  title: Text(
                    'Anti-Fraud Screen Shield',
                    style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  subtitle: Text(
                    'Block screenshots, display mirroring, and video recording',
                    style: TextStyle(color: subtextColor, fontSize: 12),
                  ),
                  value: security.isAntiFraudShieldActive,
                  onChanged: (val) {
                    bankService.updateTranzfaSecuritySettings(isAntiFraudShieldActive: val);
                  },
                ),
                Divider(color: borderColor),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: green,
                  title: Text(
                    'Shake-to-Hide Stealth Mode',
                    style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  subtitle: Text(
                    'Instantly blur balances when device is shaken',
                    style: TextStyle(color: subtextColor, fontSize: 12),
                  ),
                  value: security.isShakeToHideActive,
                  onChanged: (val) {
                    bankService.updateTranzfaSecuritySettings(isShakeToHideActive: val);
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // CONFIDENTIAL ASSETS LIST
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Confidential Vault Assets',
                style: TextStyle(
                  color: textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: green.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${vaults.length} Vaults',
                  style: const TextStyle(color: green, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          ...vaults.map((vault) {
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: green.withOpacity(0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Iconsax.lock_circle, color: green, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vault.title,
                          style: TextStyle(color: textColor, fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          vault.subtitle,
                          style: TextStyle(color: subtextColor, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${vault.currencySymbol}${_formatAmount(vault.balance)}',
                        style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      GestureDetector(
                        onTap: () => _showDepositModal(context, vault.id, vault.title),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: green.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'Deposit',
                            style: TextStyle(color: green, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }
}
