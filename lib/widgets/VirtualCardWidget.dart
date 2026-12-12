import 'package:flutter/material.dart';
import '../models/BankingModels.dart';
import '../theme/AppTheme.dart';
import 'TranzfaUi.dart';

class VirtualCardWidget extends StatefulWidget {
  final TranzfaCard card;
  final VoidCallback onToggleFreeze;

  const VirtualCardWidget({
    super.key,
    required this.card,
    required this.onToggleFreeze,
  });

  @override
  State<VirtualCardWidget> createState() => _VirtualCardWidgetState();
}

class _VirtualCardWidgetState extends State<VirtualCardWidget> {
  bool _showCvv = false;

  @override
  Widget build(BuildContext context) {
    final isMetallicObsidian = widget.card.isGoldTier;

    return Container(
      width: double.infinity,
      height: 220,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isMetallicObsidian
              ? const [
                  Color(0xFF1F242E),
                  Color(0xFF101319),
                  Color(0xFF040507),
                ]
              : const [
                  Color(0xFF092A66),
                  Color(0xFF051840),
                  Color(0xFF020B20),
                ],
        ),
        boxShadow: [
          BoxShadow(
            color: (isMetallicObsidian ? Colors.black : AppTheme.tranzfaBlue)
                .withValues(alpha: 0.42),
            blurRadius: 20,
            spreadRadius: -2,
            offset: const Offset(0, 10),
          ),
        ],
        border: Border.all(
          color: isMetallicObsidian
              ? Colors.white.withValues(alpha: 0.22)
              : AppTheme.tranzfaCyan.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: Stack(
        children: [
          // Subtle Tranzfa Orbital Background Watermark
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: TranzfaOrbitalWavesPainter(opacity: 0.14),
              ),
            ),
          ),

          // Frozen Overlay if Frozen
          if (widget.card.isFrozen)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(Icons.ac_unit, color: Colors.cyanAccent, size: 36),
                      SizedBox(height: 8),
                      Text(
                        'CARD FROZEN',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Top Row: Brand & Contactless
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      TranzfaMark(
                        size: 28,
                        goldOrbit: widget.card.isGoldTier,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'tranzfa',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                          fontSize: 17,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const Icon(
                        Icons.contactless,
                        color: Colors.white,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: widget.onToggleFreeze,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.35),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                widget.card.isFrozen ? Icons.lock_open : Icons.lock_outline,
                                color: Colors.white,
                                size: 12,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                widget.card.isFrozen ? 'Unfreeze' : 'Freeze',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              // Middle: Chip & Card Number
              Row(
                children: [
                  // Brushed Platinum EMV Chip
                  Container(
                    width: 42,
                    height: 30,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFE2E8F0), Color(0xFF94A3B8)],
                      ),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                    ),
                    child: Center(
                      child: Container(
                        width: 24,
                        height: 18,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.black.withValues(alpha: 0.28)),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        widget.card.cardNumber,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2,
                          fontFamily: 'Courier',
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              // Bottom Row: Name, Expiry, CVV & Apple Pay Badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CARDHOLDER',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.65),
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          widget.card.cardHolderName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'EXPIRES',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.65),
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        widget.card.expiryDate,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _showCvv = !_showCvv;
                      });
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CVV',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.65),
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Row(
                          children: [
                            Text(
                              _showCvv ? widget.card.cvv : '•••',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              _showCvv ? Icons.visibility_off : Icons.visibility,
                              size: 12,
                              color: Colors.white,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Apple Pay Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: const [
                        Icon(Icons.apple, color: Colors.white, size: 14),
                        SizedBox(width: 2),
                        Text(
                          'Pay',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
