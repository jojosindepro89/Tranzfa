import 'package:flutter/material.dart';
import '../theme/AppTheme.dart';
import 'TranzfaUi.dart';

/// Identifies each primary dashboard quick-link icon tile.
enum TranzfaQuickLogoKind {
  otherBanks,
  billPayments,
  cardServices,
  airtimeData,
  nqrPay,
  cardlessCash,
  govTax,
  generateInvoice,
}

/// Clean 4-up / 4-down (2 rows × 4 columns) accessible quick-link grid,
/// followed directly on the Home screen by Recent Activity.
class TranzfaQuickLinksShowcase extends StatelessWidget {
  final VoidCallback onOtherBanksTap;
  final VoidCallback onBillPaymentsTap;
  final VoidCallback onCardServicesTap;
  final VoidCallback onAirtimeTap;
  final VoidCallback onNqrPayTap;
  final VoidCallback onCardlessTap;
  final VoidCallback onGovTaxTap;
  final VoidCallback onInvoiceTap;

  const TranzfaQuickLinksShowcase({
    super.key,
    required this.onOtherBanksTap,
    required this.onBillPaymentsTap,
    required this.onCardServicesTap,
    required this.onAirtimeTap,
    required this.onNqrPayTap,
    required this.onCardlessTap,
    required this.onGovTaxTap,
    required this.onInvoiceTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quick Links',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Inter',
            color: t.textPrimary,
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 12),
        // Top Row: 4 tiles across
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _QuickLogoCard(
                  key: const Key('dashboardQuickLogoOtherBanks'),
                  kind: TranzfaQuickLogoKind.otherBanks,
                  title: 'Other Banks',
                  onTap: onOtherBanksTap,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickLogoCard(
                  key: const Key('dashboardQuickLogoBillPayments'),
                  kind: TranzfaQuickLogoKind.billPayments,
                  title: 'Bill Payments',
                  onTap: onBillPaymentsTap,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickLogoCard(
                  key: const Key('dashboardQuickLogoCardServices'),
                  kind: TranzfaQuickLogoKind.cardServices,
                  title: 'Card Services',
                  onTap: onCardServicesTap,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickLogoCard(
                  key: const Key('dashboardQuickLogoAirtime'),
                  kind: TranzfaQuickLogoKind.airtimeData,
                  title: 'Airtime & Data',
                  onTap: onAirtimeTap,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Bottom Row: 4 tiles across
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _QuickLogoCard(
                  key: const Key('dashboardQuickLogoNqrPay'),
                  kind: TranzfaQuickLogoKind.nqrPay,
                  title: 'QR Pay',
                  onTap: onNqrPayTap,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickLogoCard(
                  key: const Key('dashboardQuickLogoCardless'),
                  kind: TranzfaQuickLogoKind.cardlessCash,
                  title: 'Cardless',
                  onTap: onCardlessTap,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickLogoCard(
                  key: const Key('dashboardQuickLogoGovTax'),
                  kind: TranzfaQuickLogoKind.govTax,
                  title: 'Gov & Tax',
                  onTap: onGovTaxTap,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickLogoCard(
                  key: const Key('dashboardQuickLogoInvoice'),
                  kind: TranzfaQuickLogoKind.generateInvoice,
                  title: 'Create Invoice',
                  isHighlighted: true,
                  onTap: onInvoiceTap,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuickLogoCard extends StatelessWidget {
  final TranzfaQuickLogoKind kind;
  final String title;
  final bool isHighlighted;
  final VoidCallback onTap;

  const _QuickLogoCard({
    super.key,
    required this.kind,
    required this.title,
    this.isHighlighted = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 11),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isHighlighted
                  ? (t.isDark
                      ? Colors.white.withValues(alpha: 0.28)
                      : AppTheme.tranzfaBlue.withValues(alpha: 0.45))
                  : t.border,
              width: 1,
            ),
            boxShadow: t.isDark
                ? null
                : [
                    BoxShadow(
                      color: AppTheme.tranzfaNavy.withValues(alpha: 0.03),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TranzfaQuickLogoEmblem(kind: kind, size: 42),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textPrimary,
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Unique custom-crafted geometric monoline icon badge designed for Tranzfa
/// Quick Links so every tile carries an unmistakable fintech silhouette.
class TranzfaQuickLogoEmblem extends StatelessWidget {
  final TranzfaQuickLogoKind kind;
  final double size;

  const TranzfaQuickLogoEmblem({
    super.key,
    required this.kind,
    this.size = 42,
  });

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    return Container(
      width: size,
      height: size,
      decoration: t.iconBadgeDecoration(radius: 13),
      alignment: Alignment.center,
      child: SizedBox(
        width: size * 0.56,
        height: size * 0.56,
        child: CustomPaint(
          painter: _TranzfaQuickVectorPainter(
            kind: kind,
            color: t.iconColor,
          ),
        ),
      ),
    );
  }
}

class _TranzfaQuickVectorPainter extends CustomPainter {
  final TranzfaQuickLogoKind kind;
  final Color color;

  const _TranzfaQuickVectorPainter({
    required this.kind,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 24.0;
    final sy = size.height / 24.0;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (kind) {
      case TranzfaQuickLogoKind.otherBanks:
        // Twin bank vault arch + rapid transfer arrow underneath
        final roof = Path()
          ..moveTo(3.5 * sx, 8.2 * sy)
          ..lineTo(12.0 * sx, 3.5 * sy)
          ..lineTo(20.5 * sx, 8.2 * sy)
          ..close();
        canvas.drawPath(roof, p);
        canvas.drawLine(Offset(6.5 * sx, 8.5 * sy), Offset(6.5 * sx, 14.5 * sy), p);
        canvas.drawLine(Offset(12.0 * sx, 8.5 * sy), Offset(12.0 * sx, 14.5 * sy), p);
        canvas.drawLine(Offset(17.5 * sx, 8.5 * sy), Offset(17.5 * sx, 14.5 * sy), p);
        canvas.drawLine(Offset(4.5 * sx, 18.2 * sy), Offset(19.5 * sx, 18.2 * sy), p);
        final arr = Path()
          ..moveTo(16.6 * sx, 15.6 * sy)
          ..lineTo(19.5 * sx, 18.2 * sy)
          ..lineTo(16.6 * sx, 20.6 * sy);
        canvas.drawPath(arr, p);
        break;

      case TranzfaQuickLogoKind.billPayments:
        // Precision notched utility receipt with lightning core
        final doc = Path()
          ..moveTo(6.0 * sx, 3.8 * sy)
          ..lineTo(18.0 * sx, 3.8 * sy)
          ..lineTo(18.0 * sx, 20.2 * sy)
          ..lineTo(15.0 * sx, 18.4 * sy)
          ..lineTo(12.0 * sx, 20.2 * sy)
          ..lineTo(9.0 * sx, 18.4 * sy)
          ..lineTo(6.0 * sx, 20.2 * sy)
          ..close();
        canvas.drawPath(doc, p);
        final bolt = Path()
          ..moveTo(12.8 * sx, 7.2 * sy)
          ..lineTo(9.8 * sx, 11.6 * sy)
          ..lineTo(12.4 * sx, 11.6 * sy)
          ..lineTo(11.2 * sx, 15.4 * sy)
          ..lineTo(14.4 * sx, 10.8 * sy)
          ..lineTo(11.8 * sx, 10.8 * sy)
          ..close();
        canvas.drawPath(bolt, p);
        break;

      case TranzfaQuickLogoKind.cardServices:
        // Precision payment card + chip & contactless signal wave
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(3.4 * sx, 6.2 * sy, 17.2 * sx, 11.6 * sy),
            Radius.circular(2.6 * sx),
          ),
          p,
        );
        canvas.drawLine(Offset(3.6 * sx, 10.2 * sy), Offset(20.4 * sx, 10.2 * sy), p);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(6.2 * sx, 12.6 * sy, 3.8 * sx, 2.8 * sx),
            Radius.circular(0.8 * sx),
          ),
          p,
        );
        canvas.drawArc(
          Rect.fromCenter(center: Offset(15.2 * sx, 14.0 * sy), width: 4.5 * sx, height: 4.5 * sy),
          -0.9,
          1.8,
          false,
          p,
        );
        break;

      case TranzfaQuickLogoKind.airtimeData:
        // Wireless device with dual radiating wave
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(6.5 * sx, 5.2 * sy, 11.0 * sx, 15.6 * sy),
            Radius.circular(2.5 * sx),
          ),
          p,
        );
        canvas.drawLine(Offset(10.2 * sx, 17.8 * sy), Offset(13.8 * sx, 17.8 * sy), p);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(12 * sx, 5.0 * sy), width: 8 * sx, height: 5 * sy),
          -2.6,
          2.05,
          false,
          p,
        );
        break;

      case TranzfaQuickLogoKind.nqrPay:
        // Precision optical scan corners + geometric matrix
        final corners = Path()
          ..moveTo(3.8 * sx, 8.2 * sy)
          ..lineTo(3.8 * sx, 4.2 * sy)
          ..lineTo(8.2 * sx, 4.2 * sy)
          ..moveTo(15.8 * sx, 4.2 * sy)
          ..lineTo(20.2 * sx, 4.2 * sy)
          ..lineTo(20.2 * sx, 8.2 * sy)
          ..moveTo(3.8 * sx, 15.8 * sy)
          ..lineTo(3.8 * sx, 19.8 * sy)
          ..lineTo(8.2 * sx, 19.8 * sy)
          ..moveTo(15.8 * sx, 19.8 * sy)
          ..lineTo(20.2 * sx, 19.8 * sy)
          ..lineTo(20.2 * sx, 15.8 * sy);
        canvas.drawPath(corners, p);
        canvas.drawRect(Rect.fromLTWH(7.4 * sx, 7.6 * sy, 3.6 * sx, 3.6 * sy), p);
        canvas.drawRect(Rect.fromLTWH(13.0 * sx, 7.6 * sy, 3.6 * sx, 3.6 * sy), p);
        canvas.drawRect(Rect.fromLTWH(7.4 * sx, 13.0 * sy, 3.6 * sx, 3.6 * sy), p);
        canvas.drawCircle(Offset(14.8 * sx, 14.8 * sy), 1.4 * sx, fill);
        break;

      case TranzfaQuickLogoKind.cardlessCash:
        // Cash dispenser slot with crisp banknote & center note ring
        canvas.drawLine(Offset(3.5 * sx, 5.6 * sy), Offset(20.5 * sx, 5.6 * sy), p);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(5.6 * sx, 5.6 * sy, 12.8 * sx, 13.6 * sy),
            Radius.circular(2.0 * sx),
          ),
          p,
        );
        canvas.drawCircle(Offset(12.0 * sx, 12.4 * sy), 2.5 * sx, p);
        canvas.drawLine(Offset(8.2 * sx, 15.8 * sy), Offset(15.8 * sx, 15.8 * sy), p);
        break;

      case TranzfaQuickLogoKind.govTax:
        // Sovereign shield crest + civic check mark
        final shield = Path()
          ..moveTo(12.0 * sx, 3.4 * sy)
          ..lineTo(19.2 * sx, 6.4 * sy)
          ..lineTo(19.2 * sx, 12.0 * sy)
          ..quadraticBezierTo(19.2 * sx, 17.6 * sy, 12.0 * sx, 20.6 * sy)
          ..quadraticBezierTo(4.8 * sx, 17.6 * sy, 4.8 * sx, 12.0 * sy)
          ..lineTo(4.8 * sx, 6.4 * sy)
          ..close();
        canvas.drawPath(shield, p);
        final check = Path()
          ..moveTo(8.8 * sx, 12.0 * sy)
          ..lineTo(11.1 * sx, 14.3 * sy)
          ..lineTo(15.6 * sx, 9.6 * sy);
        canvas.drawPath(check, p);
        break;

      case TranzfaQuickLogoKind.generateInvoice:
        // Smart folded invoice sheet with AI sparkle diamond
        final page = Path()
          ..moveTo(5.6 * sx, 4.0 * sy)
          ..lineTo(14.8 * sx, 4.0 * sy)
          ..lineTo(18.6 * sx, 7.8 * sy)
          ..lineTo(18.6 * sx, 20.0 * sy)
          ..lineTo(5.6 * sx, 20.0 * sy)
          ..close();
        canvas.drawPath(page, p);
        canvas.drawLine(Offset(8.6 * sx, 11.4 * sy), Offset(15.4 * sx, 11.4 * sy), p);
        canvas.drawLine(Offset(8.6 * sx, 15.0 * sy), Offset(13.2 * sx, 15.0 * sy), p);
        final star = Path()
          ..moveTo(10.0 * sx, 6.2 * sy)
          ..lineTo(10.6 * sx, 7.6 * sy)
          ..lineTo(12.0 * sx, 8.2 * sy)
          ..lineTo(10.6 * sx, 8.8 * sy)
          ..lineTo(10.0 * sx, 10.2 * sy)
          ..lineTo(9.4 * sx, 8.8 * sy)
          ..lineTo(8.0 * sx, 8.2 * sy)
          ..lineTo(9.4 * sx, 7.6 * sy)
          ..close();
        canvas.drawPath(star, fill);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _TranzfaQuickVectorPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}
