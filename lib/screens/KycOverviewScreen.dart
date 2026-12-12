import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/BankingService.dart';
import '../widgets/TranzfaUi.dart';
import 'KycVerificationScreen.dart';

class KycOverviewScreen extends StatelessWidget {
  const KycOverviewScreen({super.key});

  String _formatCurrency(double amount) {
    if (amount < 0) return 'Unlimited';
    final intVal = amount.toInt().toString();
    final formatted = intVal.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    return '₦$formatted';
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final activeTierInfo = bankService.activeKycTierInfo;
    final todaySpent = bankService.todaySpentNgn;
    final dailyLimit = activeTierInfo.dailyLimit;
    final progress = dailyLimit > 0 ? (todaySpent / dailyLimit).clamp(0.0, 1.0) : 0.0;
    final nextUpgradeable = bankService.allKycTiers.where(
      (tier) => tier.level.index > bankService.currentKycTier.index,
    );

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              const TranzfaBackHeader(title: 'Verify your identity'),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'More verification.\nMore possibilities.',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontSize: 26,
                          height: 1.15,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Your information is encrypted and kept private.',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textMuted,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Daily spend utilization summary card
                      TranzfaSurfaceCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Daily spent limit used',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: t.textMuted,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    '${_formatCurrency(todaySpent)} / ${_formatCurrency(dailyLimit)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: t.textAccent,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            TranzfaProgressBar(value: progress),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                    ...bankService.allKycTiers.map((tier) {
                      final isCurrent = tier.level == bankService.currentKycTier;
                      final isCompleted = tier.level.index < bankService.currentKycTier.index;
                      final canUpgrade = tier.level.index > bankService.currentKycTier.index;
                      final badgeText = isCompleted
                          ? 'Complete'
                          : (isCurrent ? 'Current tier' : 'Unlock more');

                      return GestureDetector(
                        onTap: canUpgrade
                            ? () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => KycVerificationScreen(targetTier: tier.level),
                                  ),
                                )
                            : null,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(18),
                          decoration: t.cardDecoration(
                            radius: 20,
                            borderColor: isCurrent ? t.jade : null,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      tier.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: t.textPrimary,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      tier.badgeText.toUpperCase(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: isCurrent ? t.jade : t.textMuted,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  TranzfaSvgIcon(
                                    canUpgrade ? 'chevron' : 'check',
                                    size: 18,
                                    color: canUpgrade ? t.textMuted : t.jade,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                tier.description,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textMuted,
                                  fontSize: 13,
                                  height: 1.35,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: isCurrent
                                          ? t.jade.withOpacity(0.14)
                                          : t.surface,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      badgeText,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: isCurrent ? t.jade : t.textPrimary,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Daily: ${_formatCurrency(tier.dailyLimit)}',
                                      textAlign: TextAlign.end,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: t.textMuted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),

                    const SizedBox(height: 8),
                    Text(
                      'Limits depend on verification and compliance checks.',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (nextUpgradeable.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 18),
                child: TranzfaPrimaryButton(
                  label: 'Continue to ${nextUpgradeable.first.title}',
                  trailingArrow: true,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => KycVerificationScreen(
                          targetTier: nextUpgradeable.first.level,
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    ),
    );
  }
}
