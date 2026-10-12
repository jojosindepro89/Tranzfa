import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/banking_service.dart';
import 'global_usd_account_screen.dart';
import 'stablecoin_wallet_screen.dart';
import 'global_send_screen.dart';
import 'global_receive_screen.dart';
import 'global_convert_screen.dart';
import 'global_admin_screen.dart';
import 'dashboard_screen.dart';
import 'cards_screen.dart';
import 'profile_screen.dart';
import 'bills_screen.dart';

class TranzfaGlobalScreen extends StatefulWidget {
  const TranzfaGlobalScreen({super.key});

  @override
  State<TranzfaGlobalScreen> createState() => _TranzfaGlobalScreenState();
}

class _TranzfaGlobalScreenState extends State<TranzfaGlobalScreen> {
  static const green = Color(0xFF00C88C);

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
    final bankService = Provider.of<BankingService>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isDark ? const Color(0xFF040D0A) : const Color(0xFFF0F4F2);
    final cardBg = isDark ? const Color(0xFF0A1E17) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0B1F17);
    final subtextColor = isDark ? const Color(0xFF7A9489) : const Color(0xFF6B7E76);
    final borderColor = isDark ? const Color(0xFF14382B) : const Color(0xFFE0ECE6);

    final dash = bankService.globalDashboard;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: green.withOpacity(0.18),
                shape: BoxShape.circle,
              ),
              child: const Icon(Iconsax.global, color: green, size: 20),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tranzfa Global',
                  style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 18),
                ),
                const Text(
                  'USD & Stablecoin Banking',
                  style: TextStyle(color: green, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Iconsax.security_user, color: green, size: 22),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const GlobalAdminScreen()),
              );
            },
            tooltip: 'Admin Risk Controls',
          ),
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: subtextColor, size: 20),
            onPressed: () {
              bankService.refreshGlobalDashboard();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Refreshed global ledger & exchange rates'),
                  duration: Duration(seconds: 1),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 110),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // TOTAL GLOBAL BALANCE HERO CARD
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF034A34), Color(0xFF012117)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: const Color(0xFF00C88C).withOpacity(0.4), width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: green.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Text(
                                    'GLOBAL USD EQUIVALENT',
                                    style: TextStyle(
                                      color: green,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                dash.status,
                                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '\$${_formatAmount(dash.totalUsdEquivalent)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 8),

                        // AVAILABLE / PENDING SUB-ROW
                        Row(
                          children: [
                            Text(
                              'Available: \$${_formatAmount(dash.availableBalanceUsd)}',
                              style: const TextStyle(color: Color(0xFFB0C4BC), fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(width: 12),
                            Container(width: 4, height: 4, decoration: const BoxDecoration(color: Color(0xFFB0C4BC), shape: BoxShape.circle)),
                            const SizedBox(width: 12),
                            Text(
                              'Pending: \$${_formatAmount(dash.pendingBalanceUsd)}',
                              style: const TextStyle(color: Color(0xFFE5B800), fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),
                        Divider(color: Colors.white.withOpacity(0.12)),
                        const SizedBox(height: 8),

                        // LOCAL CURRENCY EQUIVALENT ROW
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Local Currency Value:',
                              style: TextStyle(color: Color(0xFF8BA398), fontSize: 12),
                            ),
                            Text(
                              '${dash.localEquivalent.symbol}${_formatAmount(dash.localEquivalent.amount)} (${dash.localEquivalent.code})',
                              style: const TextStyle(color: green, fontSize: 13, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // QUICK ACTIONS GRID
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildQuickAction(
                        icon: Iconsax.card_receive,
                        label: 'Receive',
                        color: green,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const GlobalReceiveScreen()),
                          );
                        },
                      ),
                      _buildQuickAction(
                        icon: Iconsax.send_2,
                        label: 'Send',
                        color: const Color(0xFF2196F3),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const GlobalSendScreen()),
                          );
                        },
                      ),
                      _buildQuickAction(
                        icon: Iconsax.convert_card,
                        label: 'Convert',
                        color: const Color(0xFFE5B800),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const GlobalConvertScreen()),
                          );
                        },
                      ),
                      _buildQuickAction(
                        icon: Iconsax.bank,
                        label: 'USD Account',
                        color: const Color(0xFF9C27B0),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const GlobalUsdAccountScreen()),
                          );
                        },
                      ),
                    ],
                  ),

                  const SizedBox(height: 28),

                  // USD VIRTUAL ACCOUNT CARD BANNER
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const GlobalUsdAccountScreen()),
                      );
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: green.withOpacity(0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.attach_money_rounded, color: green, size: 24),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Unique USD Banking Account',
                                      style: TextStyle(color: textColor, fontSize: 15, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: green.withOpacity(0.15),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Text('ACH & SWIFT', style: TextStyle(color: green, fontSize: 9, fontWeight: FontWeight.bold)),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Choice Bank USA • Acc: 4920...8102 • Routing: 021000021',
                                  style: TextStyle(color: subtextColor, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.arrow_forward_ios_rounded, color: subtextColor, size: 14),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // STABLECOIN BALANCES SECTION
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Supported Stablecoin Balances',
                        style: TextStyle(color: textColor, fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: green.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'Total: \$${_formatAmount(dash.stablecoinBalanceTotal)}',
                          style: const TextStyle(color: green, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  ...dash.stablecoins.map((coin) {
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
                              color: coin.code == 'USDC'
                                  ? const Color(0xFF2775CA).withOpacity(0.15)
                                  : (coin.code == 'USDT' ? const Color(0xFF26A17B).withOpacity(0.15) : green.withOpacity(0.15)),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                coin.code.substring(0, 2),
                                style: TextStyle(
                                  color: coin.code == 'USDC'
                                      ? const Color(0xFF2775CA)
                                      : (coin.code == 'USDT' ? const Color(0xFF26A17B) : green),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${coin.name} (${coin.code})',
                                  style: TextStyle(color: textColor, fontSize: 15, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'Solana • Ethereum • Polygon • Base',
                                  style: TextStyle(color: Color(0xFF7A9489), fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '\$${_formatAmount(coin.balance)}',
                                style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              GestureDetector(
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(builder: (_) => StablecoinWalletScreen(assetCode: coin.code)),
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: green.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Text(
                                    'Manage Wallet',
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

                  const SizedBox(height: 28),

                  // CARD STABLECOIN SPENDING BANNER
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF141F2B), Color(0xFF080D13)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFF23364A), width: 1.2),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: const [
                                Icon(Iconsax.card, color: Colors.white, size: 20),
                                SizedBox(width: 8),
                                Text(
                                  'Tranzfa Card Stablecoin Spending',
                                  style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: green.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text('AUTO-CONVERT', style: TextStyle(color: green, fontSize: 9, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Spend your USDC or USDT balances anywhere Visa/Mastercard is accepted worldwide with instant real-time settlement.',
                          style: TextStyle(color: Color(0xFF90A4AE), fontSize: 12, height: 1.35),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const CardsScreen()),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: green,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          ),
                          icon: const Icon(Iconsax.card, size: 16),
                          label: const Text('View Tranzfa Cards', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),

            // FLOATING BOTTOM NAVIGATION BAR
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: _navBar(isDark: isDark, borderColor: borderColor, subtextColor: subtextColor, context: context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAction({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: color.withOpacity(0.14),
              shape: BoxShape.circle,
              border: Border.all(color: color.withOpacity(0.3), width: 1.2),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _navBar({required bool isDark, required Color borderColor, required Color subtextColor, required BuildContext context}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0B1713) : Colors.white,
        borderRadius: BorderRadius.circular(36),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _navItem(Iconsax.home_2, 'Home', false, subtextColor, green, () {
            Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const DashboardScreen()));
          }),
          _navItem(Iconsax.global, 'Global', true, subtextColor, green, () {}),
          _navItem(Iconsax.card, 'Cards', false, subtextColor, green, () {
            Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const CardsScreen()));
          }),
          _navItem(Iconsax.receipt_text, 'Bills', false, subtextColor, green, () {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BillsScreen()));
          }),
          _navItem(Iconsax.user, 'Profile', false, subtextColor, green, () {
            Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const ProfileScreen()));
          }),
        ],
      ),
    );
  }

  Widget _navItem(IconData icon, String label, bool active, Color subtextColor, Color green, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: active ? green : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(icon, color: active ? Colors.black : subtextColor, size: 20),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: active ? green : subtextColor,
              fontSize: 10,
              fontWeight: active ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
