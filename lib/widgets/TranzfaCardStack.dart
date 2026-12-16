import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import '../models/BankingModels.dart';
import 'TranzfaUi.dart';

/// Sharp, multi-brand 1-2-3 interactive stacked card deck for Verve,
/// Gold Mastercard, and Visa cards.
class TranzfaCardStack extends StatelessWidget {
  final List<TranzfaCard> cards;
  final int activeIndex;
  final bool revealDetails;
  final ValueChanged<int> onSelectCard;
  final VoidCallback? onCopyNumber;

  const TranzfaCardStack({
    super.key,
    required this.cards,
    required this.activeIndex,
    required this.revealDetails,
    required this.onSelectCard,
    this.onCopyNumber,
  });

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();
    final t = TranzfaTokens.of(context);
    final count = cards.length;
    final safeActive = activeIndex.clamp(0, count - 1);

    // Order from back-most to front-most so index 0 peeks at top,
    // index 1 peeks below it, and the active card sits cleanly in front.
    final backToFront = <int>[];
    for (int offset = count - 1; offset >= 1; offset--) {
      backToFront.add((safeActive + offset) % count);
    }
    backToFront.add(safeActive);

    const double headerPeekHeight = 42;
    const double frontCardHeight = 222;
    final double stackHeight = ((count - 1) * headerPeekHeight) + frontCardHeight;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Tactile 1 • 2 • 3 Deck Selector Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: List.generate(count, (index) {
              final card = cards[index];
              final selected = index == safeActive;
              final style = _CardVisualPalette.forCard(card);
              return Padding(
                padding: EdgeInsets.only(right: index == count - 1 ? 0 : 8),
                child: GestureDetector(
                  key: Key('cardDeckPill_${card.brand.toLowerCase()}'),
                  onTap: () => onSelectCard(index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? (card.brand.toUpperCase() == 'MASTERCARD'
                              ? const Color(0xFF2A200D)
                              : t.textAccent.withValues(alpha: t.isDark ? 0.14 : 0.1))
                          : t.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected
                            ? style.pillBorderColor(t)
                            : t.border,
                        width: selected ? 1.3 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: style.swatchColors,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                              width: 0.7,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${index + 1}',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: style.indexTextColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          _shortBrandTitle(card.brand),
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: selected
                                ? (card.brand.toUpperCase() == 'MASTERCARD'
                                    ? const Color(0xFFF3D574)
                                    : t.textPrimary)
                                : t.textMuted,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '••${_last4(card.cardNumber)}',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: selected &&
                                    card.brand.toUpperCase() == 'MASTERCARD'
                                ? const Color(0xFFE7C568).withValues(alpha: 0.85)
                                : t.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 14),

        // 1-2-3 Layered Card Stack
        SizedBox(
          height: stackHeight,
          width: double.infinity,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxW = constraints.maxWidth;
              return Stack(
                clipBehavior: Clip.none,
                children: List.generate(backToFront.length, (slot) {
                  final cardIdx = backToFront[slot];
                  final card = cards[cardIdx];
                  final isFront = slot == backToFront.length - 1;
                  final depthFromFront = (backToFront.length - 1) - slot;
                  final topOffset = slot * headerPeekHeight;
                  final horizontalInset = depthFromFront * 10.0;
                  final cardWidth = (maxW - (horizontalInset * 2)).clamp(
                    220.0,
                    maxW,
                  );

                  return AnimatedPositioned(
                    key: ValueKey(card.id),
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    top: topOffset,
                    left: horizontalInset,
                    width: cardWidth,
                    height: frontCardHeight,
                    child: GestureDetector(
                      key: Key('stackedCard_${card.brand.toLowerCase()}'),
                      onTap: isFront ? onCopyNumber : () => onSelectCard(cardIdx),
                      child: _StackedCardFace(
                        card: card,
                        deckPosition: cardIdx + 1,
                        totalCards: count,
                        isFront: isFront,
                        revealDetails: isFront && revealDetails,
                      ),
                    ),
                  );
                }),
              );
            },
          ),
        ),
      ],
    );
  }

  static String _shortBrandTitle(String brand) {
    switch (brand.toUpperCase()) {
      case 'MASTERCARD':
        return 'Mastercard';
      case 'VISA':
        return 'Visa';
      case 'VERVE':
        return 'Verve';
      default:
        return brand;
    }
  }

  static String _last4(String cardNumber) {
    final clean = cardNumber.replaceAll(' ', '');
    if (clean.length >= 4) return clean.substring(clean.length - 4);
    return '4821';
  }
}

class _StackedCardFace extends StatelessWidget {
  final TranzfaCard card;
  final int deckPosition;
  final int totalCards;
  final bool isFront;
  final bool revealDetails;

  const _StackedCardFace({
    required this.card,
    required this.deckPosition,
    required this.totalCards,
    required this.isFront,
    required this.revealDetails,
  });

  @override
  Widget build(BuildContext context) {
    final palette = _CardVisualPalette.forCard(card);
    final clean = card.cardNumber.replaceAll(' ', '');
    final last4 = clean.length >= 4 ? clean.substring(clean.length - 4) : '4821';
    final formattedFull = clean.length >= 16
        ? '${clean.substring(0, 4)}   ${clean.substring(4, 8)}   ${clean.substring(8, 12)}   ${clean.substring(12, 16)}'
        : card.cardNumber;
    final displayNumber = revealDetails
        ? formattedFull
        : '••••   ••••   ••••   $last4';

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: const Alignment(-0.9, -0.9),
          end: const Alignment(0.95, 0.95),
          colors: card.isFrozen
              ? const [Color(0xFF1F2734), Color(0xFF131822), Color(0xFF0A0D12)]
              : palette.gradientColors,
          stops: card.isFrozen ? null : palette.stops,
        ),
        border: Border.all(
          color: card.isFrozen
              ? const Color(0xFFFF7A7A).withValues(alpha: 0.65)
              : palette.borderColor.withValues(alpha: isFront ? 0.9 : 0.65),
          width: isFront ? 1.35 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: (card.isFrozen ? Colors.black : palette.shadowColor)
                .withValues(alpha: isFront ? 0.42 : 0.26),
            blurRadius: isFront ? 24 : 12,
            offset: Offset(0, isFront ? 12 : 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Fine architectural guilloche & shimmer geometry
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _CardGuillochePainter(
                  strokeColor: palette.guillocheColor,
                  isGold: palette.isGoldMastercard,
                ),
              ),
            ),
          ),

          // Main Card Content
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Top Peek Strip (always crisp whether card is stacked back or front)
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.34),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: palette.pillAccent.withValues(alpha: 0.42),
                          width: 0.7,
                        ),
                      ),
                      child: Text(
                        '0$deckPosition/0$totalCards',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: palette.pillAccent,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TranzfaMark(
                      size: 22,
                      goldOrbit: palette.isGoldMastercard,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'tranzfa • ${card.cardType.toUpperCase()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: palette.headerTextColor,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (card.isFrozen)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2.5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFC24141).withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: const Text(
                          'FROZEN',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: Color(0xFFFFC5C5),
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      )
                    else
                      _MiniNetworkTag(brand: card.brand),
                  ],
                ),

                // Middle Row: Authentic Gold or Platinum EMV Chip + Contactless NFC
                Row(
                  children: [
                    _ArchitecturalEmvChip(isGold: palette.isGoldMastercard),
                    const SizedBox(width: 10),
                    Icon(
                      Icons.wifi_rounded,
                      color: palette.headerTextColor.withValues(alpha: 0.7),
                      size: 18,
                    ),
                    const Spacer(),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: Text(
                          card.fundingCurrency != 'NGN'
                              ? '${card.fundingCurrency} • 2% BACK'
                              : (card.isVirtual ? 'VIRTUAL' : 'PHYSICAL'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color:
                                palette.headerTextColor.withValues(alpha: 0.88),
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // PAN / Card Number
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          displayNumber,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: palette.panTextColor,
                            fontSize: 18.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.4,
                          ),
                        ),
                      ),
                    ),
                    if (isFront) ...[
                      const SizedBox(width: 8),
                      Icon(
                        Iconsax.copy,
                        color: palette.headerTextColor.withValues(alpha: 0.65),
                        size: 14,
                      ),
                    ],
                  ],
                ),

                // Footer Metadata: Holder, Expiry, CVV + Large Brand Emblem
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'CARDHOLDER',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: palette.subtleLabelColor,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            card.cardHolderName.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'VALID',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: palette.subtleLabelColor,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            card.expiryDate,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'CVV',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: palette.subtleLabelColor,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            revealDetails ? card.cvv : '•••',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    _BrandArtworkFooter(brand: card.brand),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardVisualPalette {
  final List<Color> gradientColors;
  final List<double> stops;
  final Color borderColor;
  final Color shadowColor;
  final Color guillocheColor;
  final Color pillAccent;
  final Color headerTextColor;
  final Color panTextColor;
  final Color subtleLabelColor;
  final List<Color> swatchColors;
  final Color indexTextColor;
  final bool isGoldMastercard;

  const _CardVisualPalette({
    required this.gradientColors,
    required this.stops,
    required this.borderColor,
    required this.shadowColor,
    required this.guillocheColor,
    required this.pillAccent,
    required this.headerTextColor,
    required this.panTextColor,
    required this.subtleLabelColor,
    required this.swatchColors,
    required this.indexTextColor,
    this.isGoldMastercard = false,
  });

  Color pillBorderColor(TranzfaTokens t) =>
      isGoldMastercard ? const Color(0xFFD4AF37) : t.textAccent;

  factory _CardVisualPalette.forCard(TranzfaCard card) {
    switch (card.brand.toUpperCase()) {
      case 'MASTERCARD':
        return const _CardVisualPalette(
          isGoldMastercard: true,
          gradientColors: [
            Color(0xFF140F06),
            Color(0xFF3E2D0F),
            Color(0xFF9F7A2B),
            Color(0xFFD9B654),
            Color(0xFF281D09),
          ],
          stops: [0.0, 0.28, 0.56, 0.78, 1.0],
          borderColor: Color(0xFFE6C66A),
          shadowColor: Color(0xFF7D5C17),
          guillocheColor: Color(0xFFFFF0BC),
          pillAccent: Color(0xFFF6DB83),
          headerTextColor: Color(0xFFFFF2C8),
          panTextColor: Colors.white,
          subtleLabelColor: Color(0xFFE5CFA0),
          swatchColors: [Color(0xFFF4D36A), Color(0xFFB58927)],
          indexTextColor: Color(0xFF1A1205),
        );
      case 'VISA':
        return const _CardVisualPalette(
          gradientColors: [
            Color(0xFF0A0D13),
            Color(0xFF161C28),
            Color(0xFF252D3D),
            Color(0xFF0E121B),
          ],
          stops: [0.0, 0.38, 0.72, 1.0],
          borderColor: Color(0xFF6B778D),
          shadowColor: Color(0xFF000000),
          guillocheColor: Color(0xFFFFFFFF),
          pillAccent: Color(0xFFE2E8F0),
          headerTextColor: Color(0xFFF1F5F9),
          panTextColor: Colors.white,
          subtleLabelColor: Color(0xFF94A3B8),
          swatchColors: [Color(0xFF334155), Color(0xFF0F172A)],
          indexTextColor: Colors.white,
        );
      default: // VERVE Royal Sapphire
        return const _CardVisualPalette(
          gradientColors: [
            Color(0xFF020B20),
            Color(0xFF093275),
            Color(0xFF1150AD),
            Color(0xFF04173E),
          ],
          stops: [0.0, 0.38, 0.72, 1.0],
          borderColor: Color(0xFF4B8CEB),
          shadowColor: Color(0xFF07255C),
          guillocheColor: Color(0xFF93C5FD),
          pillAccent: Color(0xFF93C5FD),
          headerTextColor: Colors.white,
          panTextColor: Colors.white,
          subtleLabelColor: Color(0xFFBFDBFE),
          swatchColors: [Color(0xFF1668C4), Color(0xFF04173E)],
          indexTextColor: Colors.white,
        );
    }
  }
}

class _ArchitecturalEmvChip extends StatelessWidget {
  final bool isGold;

  const _ArchitecturalEmvChip({required this.isGold});

  @override
  Widget build(BuildContext context) {
    final colors = isGold
        ? const [Color(0xFFFFEEAE), Color(0xFFD5A93D), Color(0xFF8C6615)]
        : const [Color(0xFFF1F5F9), Color(0xFFCBD5E1), Color(0xFF94A3B8)];

    return Container(
      width: 40,
      height: 29,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: Colors.white.withValues(alpha: isGold ? 0.65 : 0.45),
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _ChipCircuitPainter(
          lineColor: isGold
              ? const Color(0xFF4D3405).withValues(alpha: 0.5)
              : const Color(0xFF1E293B).withValues(alpha: 0.42),
        ),
      ),
    );
  }
}

class _ChipCircuitPainter extends CustomPainter {
  final Color lineColor;

  const _ChipCircuitPainter({required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = lineColor
      ..strokeWidth = 0.9
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(0, size.height * 0.34),
      Offset(size.width, size.height * 0.34),
      p,
    );
    canvas.drawLine(
      Offset(0, size.height * 0.67),
      Offset(size.width, size.height * 0.67),
      p,
    );
    canvas.drawLine(
      Offset(size.width * 0.32, 0),
      Offset(size.width * 0.32, size.height),
      p,
    );
    canvas.drawLine(
      Offset(size.width * 0.68, 0),
      Offset(size.width * 0.68, size.height),
      p,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          size.width * 0.32,
          size.height * 0.28,
          size.width * 0.68,
          size.height * 0.72,
        ),
        const Radius.circular(3),
      ),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant _ChipCircuitPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor;
}

class _CardGuillochePainter extends CustomPainter {
  final Color strokeColor;
  final bool isGold;

  const _CardGuillochePainter({
    required this.strokeColor,
    required this.isGold,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final arcPaint = Paint()
      ..color = strokeColor.withValues(alpha: isGold ? 0.14 : 0.1)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final center = Offset(size.width * 0.88, size.height * 0.18);
    for (int i = 1; i <= 5; i++) {
      canvas.drawCircle(center, 34.0 * i, arcPaint);
    }

    if (isGold) {
      final sheenPaint = Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            const Color(0xFFFFF3C4).withValues(alpha: 0.12),
            Colors.transparent,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Offset.zero & size);
      final path = Path()
        ..moveTo(size.width * 0.28, 0)
        ..lineTo(size.width * 0.56, 0)
        ..lineTo(size.width * 0.22, size.height)
        ..lineTo(-size.width * 0.05, size.height)
        ..close();
      canvas.drawPath(path, sheenPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CardGuillochePainter oldDelegate) =>
      oldDelegate.strokeColor != strokeColor || oldDelegate.isGold != isGold;
}

class _MiniNetworkTag extends StatelessWidget {
  final String brand;

  const _MiniNetworkTag({required this.brand});

  @override
  Widget build(BuildContext context) {
    switch (brand.toUpperCase()) {
      case 'MASTERCARD':
        return SizedBox(
          width: 28,
          height: 16,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                child: Container(
                  width: 15,
                  height: 15,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFFEB001B),
                  ),
                ),
              ),
              Positioned(
                left: 10,
                child: Container(
                  width: 15,
                  height: 15,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFF79E1B).withValues(alpha: 0.92),
                  ),
                ),
              ),
            ],
          ),
        );
      case 'VISA':
        return const Text(
          'VISA',
          style: TextStyle(
            fontFamily: 'Inter',
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w900,
            fontStyle: FontStyle.italic,
            letterSpacing: 1.0,
          ),
        );
      default:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(6),
          ),
          child: const Text(
            'VERVE',
            style: TextStyle(
              fontFamily: 'Inter',
              color: Colors.white,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        );
    }
  }
}

class _BrandArtworkFooter extends StatelessWidget {
  final String brand;

  const _BrandArtworkFooter({required this.brand});

  @override
  Widget build(BuildContext context) {
    switch (brand.toUpperCase()) {
      case 'MASTERCARD':
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SizedBox(
              width: 40,
              height: 24,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFFEB001B),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 15,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFF79E1B).withValues(alpha: 0.92),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Text(
              'mastercard',
              style: TextStyle(
                fontFamily: 'Inter',
                color: Color(0xFFFFEAB1),
                fontSize: 8.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
          ],
        );
      case 'VISA':
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Text(
              'VISA',
              style: TextStyle(
                fontFamily: 'Inter',
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w900,
                fontStyle: FontStyle.italic,
                letterSpacing: 1.4,
                height: 1.0,
              ),
            ),
            Container(
              width: 34,
              height: 2,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(
                color: const Color(0xFF93C5FD),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        );
      default:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: const Color(0xFFDC2626),
                borderRadius: BorderRadius.circular(4),
              ),
              alignment: Alignment.center,
              child: const Text(
                'V',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: Colors.white,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 5),
            const Text(
              'verve',
              style: TextStyle(
                fontFamily: 'Inter',
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
              ),
            ),
          ],
        );
    }
  }
}
