import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../services/BankingService.dart';
import '../widgets/TranzfaUi.dart';
import 'DashboardScreen.dart';
import 'SendMoneyScreen.dart';

class TransactionReceiptScreen extends StatelessWidget {
  final String recipientName;
  final String bankName;
  final String? bankLogoText;
  final Color? bankLogoColor;
  final double amount;
  final String currencySymbol;
  final String transactionRef;
  final String dateTimeText;
  final String transactionFee;
  final String statusText;

  const TransactionReceiptScreen({
    super.key,
    required this.recipientName,
    required this.bankName,
    this.bankLogoText,
    this.bankLogoColor,
    required this.amount,
    this.currencySymbol = '₦',
    required this.transactionRef,
    required this.dateTimeText,
    required this.transactionFee,
    this.statusText = 'Successful',
  });

  String _formatAmount(double value) {
    final parts = value.toStringAsFixed(2).split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '$intPart.${parts[1]}';
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context, listen: false);
    final normalizedStatus = statusText.toUpperCase().replaceAll('_', ' ');
    final isPending = {
      'PENDING',
      'PROCESSING',
      'ACCEPTED',
      'HELD FOR REVIEW',
      'PENDING VERIFICATION',
    }.contains(normalizedStatus);
    final accentColor = isPending ? t.amber : t.jade;
    final senderName = bankService.userFullName.isNotEmpty
        ? bankService.userFullName
        : 'Tranzfa Account';

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              TranzfaBackHeader(
                title: 'Transfer receipt',
                onBack: () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(
                        builder: (_) => const DashboardScreen(),
                      ),
                      (route) => false,
                    );
                  }
                },
              ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
                child: Column(
                  children: [
                    if (isPending) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: t.card,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: t.amber),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TranzfaSvgIcon('lock', size: 18, color: t.amber),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Transaction held for review',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: t.amber,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'This transfer is awaiting anti-fraud and compliance clearance.',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: t.textMuted,
                                      fontSize: 12,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // ── MAIN TRANZFA RECEIPT CARD ──
                    TranzfaSurfaceCard(
                      padding: const EdgeInsets.all(22),
                      radius: 24,
                      child: Column(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: t.tileDecoration(radius: 20),
                            child: Center(
                              child: TranzfaSvgIcon(
                                isPending ? 'lock' : 'check',
                                size: 28,
                                color: accentColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            isPending ? 'Transfer pending review' : 'Transfer successful',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: t.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '$currencySymbol${_formatAmount(amount)}',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: t.textPrimary,
                              fontSize: 34,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -1.0,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            dateTimeText,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: t.textMuted,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Divider(color: t.border, height: 1),
                          const SizedBox(height: 20),

                          _buildReceiptRow(t, 'Recipient', recipientName),
                          const SizedBox(height: 16),
                          _buildReceiptRow(t, 'Bank', bankName),
                          const SizedBox(height: 16),
                          _buildReceiptRow(t, 'From', senderName),
                          const SizedBox(height: 16),
                          _buildReceiptRow(t, 'Fee', transactionFee),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Reference',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textMuted,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Flexible(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        transactionRef,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          color: t.textPrimary,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    GestureDetector(
                                      onTap: () {
                                        Clipboard.setData(ClipboardData(text: transactionRef));
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Transaction reference copied')),
                                        );
                                      },
                                      child: Icon(Icons.copy_rounded, size: 15, color: t.jade),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          Divider(color: t.border, height: 1),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'tranzfa',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    color: t.textPrimary,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'BANK TRANSFER',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    color: t.textMuted,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    TranzfaPrimaryButton(
                      label: 'Share receipt',
                      iconName: 'share',
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(
                            text:
                                'Tranzfa Receipt\nAmount: $currencySymbol${_formatAmount(amount)}\nRecipient: $recipientName ($bankName)\nRef: $transactionRef',
                          ),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Receipt summary copied to share')),
                        );
                      },
                    ),

                    const SizedBox(height: 10),

                    TranzfaSecondaryButton(
                      label: 'Repeat transfer',
                      iconName: 'send',
                      height: 48,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const SendMoneyScreen(initialTab: 2),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    GestureDetector(
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Receipt prepared for PDF export')),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TranzfaSvgIcon('download', size: 16, color: t.textMuted),
                            const SizedBox(width: 8),
                            Text(
                              'Save as PDF',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textMuted,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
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

  Widget _buildReceiptRow(TranzfaTokens t, String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Inter',
            color: t.textMuted,
            fontSize: 13.5,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
