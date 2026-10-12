import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/banking_service.dart';

class GlobalSendScreen extends StatefulWidget {
  const GlobalSendScreen({super.key});

  @override
  State<GlobalSendScreen> createState() => _GlobalSendScreenState();
}

class _GlobalSendScreenState extends State<GlobalSendScreen> {
  String _selectedRecipientType = 'BANK'; // 'BANK', 'WALLET', 'P2P'
  String _selectedAsset = 'USD';
  String _selectedNetwork = 'solana';

  final TextEditingController _recipientController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _bankNameController = TextEditingController();
  final TextEditingController _accountNoController = TextEditingController();
  final TextEditingController _swiftController = TextEditingController();
  final TextEditingController _memoController = TextEditingController();

  static const green = Color(0xFF00C88C);

  String _formatAmount(double amount) {
    final parts = amount.toStringAsFixed(2).split('.');
    final integerPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    return '$integerPart.${parts[1]}';
  }

  void _showConfirmationModal() {
    final bankService = Provider.of<BankingService>(context, listen: false);
    final amt = double.tryParse(_amountController.text.trim()) ?? 0.0;
    if (amt <= 0) return;

    const tranzfaFee = 1.50;
    const networkFee = 0.10;
    final totalDebit = amt + tranzfaFee + networkFee;
    final recipientName = _recipientController.text.trim().isEmpty ? 'Beneficiary' : _recipientController.text.trim();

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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Confirm International Transfer',
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.grey),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F241C) : const Color(0xFFF4F7F5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    _confirmRow('Transfer Amount:', '\$${_formatAmount(amt)} $_selectedAsset', isDark),
                    const Divider(height: 20),
                    _confirmRow('Exchange Rate:', '1 $_selectedAsset = 1.00 USD', isDark),
                    const Divider(height: 20),
                    _confirmRow('Tranzfa Fee:', '\$${tranzfaFee.toStringAsFixed(2)}', isDark),
                    const Divider(height: 20),
                    _confirmRow('Network Fee:', '\$${networkFee.toStringAsFixed(2)}', isDark),
                    const Divider(height: 20),
                    _confirmRow('Recipient Receives:', '\$${_formatAmount(amt)} $_selectedAsset', isDark, isHighlight: true),
                    const Divider(height: 20),
                    _confirmRow('Total Debit:', '\$${_formatAmount(totalDebit)}', isDark, isBold: true),
                    const Divider(height: 20),
                    _confirmRow('Estimated Arrival:', _selectedRecipientType == 'WALLET' ? '2-5 minutes' : '1 business day', isDark),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () async {
                    final res = await bankService.executeGlobalTransfer(
                      recipientType: _selectedRecipientType,
                      recipient: recipientName,
                      amount: amt,
                      currency: _selectedAsset,
                      network: _selectedNetwork,
                      memo: _memoController.text.trim(),
                    );

                    Navigator.pop(ctx);
                    Navigator.pop(context);

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(res['message'] ?? 'Transfer submitted successfully!'),
                        backgroundColor: res['success'] == true ? green : Colors.redAccent,
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                  ),
                  child: const Text('Confirm & Authorize Transfer', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _confirmRow(String title, String val, bool isDark, {bool isHighlight = false, bool isBold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: TextStyle(color: isDark ? const Color(0xFF7A9489) : Colors.grey[700], fontSize: 13)),
        Text(
          val,
          style: TextStyle(
            color: isHighlight ? green : (isDark ? Colors.white : Colors.black),
            fontSize: isBold || isHighlight ? 15 : 13,
            fontWeight: isBold || isHighlight ? FontWeight.bold : FontWeight.w600,
          ),
        ),
      ],
    );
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
        title: const Text('International Money Transfer', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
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
              // RECIPIENT TYPE SELECTOR TABS
              Row(
                children: [
                  _typeTab('International Bank', 'BANK', Iconsax.bank),
                  const SizedBox(width: 8),
                  _typeTab('Crypto Wallet', 'WALLET', Iconsax.wallet_3),
                  const SizedBox(width: 8),
                  _typeTab('Tranzfa P2P', 'P2P', Iconsax.user),
                ],
              ),

              const SizedBox(height: 24),

              // ASSET & NETWORK SELECTION
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Asset', style: TextStyle(color: subtextColor, fontSize: 12, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: borderColor)),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: _selectedAsset,
                              dropdownColor: cardBg,
                              style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
                              items: ['USD', 'USDC', 'USDT', 'USDe'].map((a) => DropdownMenuItem(value: a, child: Text(a))).toList(),
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedAsset = val);
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_selectedRecipientType == 'WALLET') ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Network', style: TextStyle(color: subtextColor, fontSize: 12, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: borderColor)),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                isExpanded: true,
                                value: _selectedNetwork,
                                dropdownColor: cardBg,
                                style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
                                items: ['solana', 'ethereum', 'polygon', 'base'].map((n) => DropdownMenuItem(value: n, child: Text(n.toUpperCase()))).toList(),
                                onChanged: (val) {
                                  if (val != null) setState(() => _selectedNetwork = val);
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 20),

              // DYNAMIC FORM FIELDS
              TextField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 18),
                decoration: InputDecoration(
                  labelText: 'Transfer Amount ($_selectedAsset)',
                  labelStyle: const TextStyle(color: green, fontSize: 13),
                  filled: true,
                  fillColor: cardBg,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: borderColor)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: green, width: 1.5)),
                ),
              ),

              const SizedBox(height: 14),

              TextField(
                controller: _recipientController,
                style: TextStyle(color: textColor),
                decoration: InputDecoration(
                  labelText: _selectedRecipientType == 'WALLET'
                      ? 'Recipient Wallet Address'
                      : (_selectedRecipientType == 'P2P' ? 'Tranzfa Tag (e.g. @david)' : 'Recipient Full Name'),
                  labelStyle: TextStyle(color: subtextColor, fontSize: 13),
                  filled: true,
                  fillColor: cardBg,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: borderColor)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: green, width: 1.5)),
                ),
              ),

              if (_selectedRecipientType == 'BANK') ...[
                const SizedBox(height: 14),
                TextField(
                  controller: _bankNameController,
                  style: TextStyle(color: textColor),
                  decoration: InputDecoration(
                    labelText: 'Bank Name & Country',
                    labelStyle: TextStyle(color: subtextColor, fontSize: 13),
                    filled: true,
                    fillColor: cardBg,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: borderColor)),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _accountNoController,
                  style: TextStyle(color: textColor),
                  decoration: InputDecoration(
                    labelText: 'Account Number / IBAN',
                    labelStyle: TextStyle(color: subtextColor, fontSize: 13),
                    filled: true,
                    fillColor: cardBg,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: borderColor)),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _swiftController,
                  style: TextStyle(color: textColor),
                  decoration: InputDecoration(
                    labelText: 'SWIFT / BIC / ACH Routing Number',
                    labelStyle: TextStyle(color: subtextColor, fontSize: 13),
                    filled: true,
                    fillColor: cardBg,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: borderColor)),
                  ),
                ),
              ],

              const SizedBox(height: 14),
              TextField(
                controller: _memoController,
                style: TextStyle(color: textColor),
                decoration: InputDecoration(
                  labelText: 'Payment Reference / Memo (Optional)',
                  labelStyle: TextStyle(color: subtextColor, fontSize: 13),
                  filled: true,
                  fillColor: cardBg,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: borderColor)),
                ),
              ),

              const SizedBox(height: 28),

              // SUBMIT REVIEW BUTTON
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _showConfirmationModal,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                  ),
                  icon: const Icon(Iconsax.eye, size: 18),
                  label: const Text('Review Transfer Summary', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _typeTab(String title, String key, IconData icon) {
    final isSelected = _selectedRecipientType == key;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedRecipientType = key),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? green : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isSelected ? green : Colors.white24),
          ),
          child: Column(
            children: [
              Icon(icon, color: isSelected ? Colors.black : Colors.white70, size: 18),
              const SizedBox(height: 4),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSelected ? Colors.black : Colors.white,
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
