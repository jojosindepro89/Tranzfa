import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/banking_service.dart';

class GlobalAdminScreen extends StatefulWidget {
  const GlobalAdminScreen({super.key});

  @override
  State<GlobalAdminScreen> createState() => _GlobalAdminScreenState();
}

class _GlobalAdminScreenState extends State<GlobalAdminScreen> {
  static const green = Color(0xFF00C88C);

  @override
  Widget build(BuildContext context) {
    final bankService = Provider.of<BankingService>(context);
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
        title: const Text('Global Admin & Risk Audit Control', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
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
              // ADMIN CONTROL HEADER
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2C1E04), Color(0xFF140E02)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFE5B800).withOpacity(0.5), width: 1.2),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE5B800).withOpacity(0.18),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Iconsax.shield_tick, color: Color(0xFFE5B800), size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'Administrative Governance & Audit',
                            style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Monitor double-entry ledger consistency, review AML risk flags, and configure system fees.',
                            style: TextStyle(color: Color(0xFFD4C28D), fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              Text(
                'System Fee & Limit Configurations',
                style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    _adminRow('USD Deposit Fee:', '0.0% (Zero Fee)', textColor, subtextColor),
                    Divider(color: borderColor, height: 20),
                    _adminRow('Withdrawal Fixed Fee:', '\$1.50 USD', textColor, subtextColor),
                    Divider(color: borderColor, height: 20),
                    _adminRow('International Transfer Fee:', '0.25%', textColor, subtextColor),
                    Divider(color: borderColor, height: 20),
                    _adminRow('FX Conversion Fee:', '0.15%', textColor, subtextColor),
                    Divider(color: borderColor, height: 20),
                    _adminRow('Card Auto-Convert Fee:', '0.50%', textColor, subtextColor),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              Text(
                'Recent Compliance Risk Alerts',
                style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: green.withOpacity(0.15), shape: BoxShape.circle),
                      child: const Icon(Iconsax.tick_circle, color: green, size: 20),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('No Active AML Flags', style: TextStyle(color: textColor, fontSize: 14, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 2),
                          Text('All international transfers and conversions passed automated risk engine checks.', style: TextStyle(color: subtextColor, fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _adminRow(String label, String val, Color textColor, Color subtextColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: subtextColor, fontSize: 13)),
        Text(val, style: TextStyle(color: textColor, fontSize: 13, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
