import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:iconsax/iconsax.dart';
import '../screens/AiAssistantScreen.dart';
import '../theme/AppTheme.dart';

/// Semantic color, gradient, and surface tokens aligned 1:1 with the Tranzfa design system.
class TranzfaTokens {
  final bool isDark;
  final Color bg;
  final Color card;
  final Color surface;
  final Color border;
  final Color navBorder;
  final Color metalBorder;
  final Color textPrimary;
  final Color textMuted;
  final Color textAccent;
  final Color progressTrack;

  const TranzfaTokens._({
    required this.isDark,
    required this.bg,
    required this.card,
    required this.surface,
    required this.border,
    required this.navBorder,
    required this.metalBorder,
    required this.textPrimary,
    required this.textMuted,
    required this.textAccent,
    required this.progressTrack,
  });

  factory TranzfaTokens.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark
        ? const TranzfaTokens._(
            isDark: true,
            bg: AppTheme.darkBg,
            card: AppTheme.darkCard,
            surface: AppTheme.darkSurface,
            border: AppTheme.darkCardBorder,
            navBorder: AppTheme.darkNavBorder,
            metalBorder: AppTheme.darkMetalBorder,
            textPrimary: AppTheme.darkTextPrimary,
            textMuted: AppTheme.darkTextSecondary,
            textAccent: AppTheme.darkTextAccent,
            progressTrack: AppTheme.darkProgressTrack,
          )
        : const TranzfaTokens._(
            isDark: false,
            bg: AppTheme.lightBg,
            card: AppTheme.lightCard,
            surface: AppTheme.lightSurface,
            border: AppTheme.lightCardBorder,
            navBorder: AppTheme.lightNavBorder,
            metalBorder: AppTheme.lightMetalBorder,
            textPrimary: AppTheme.lightTextPrimary,
            textMuted: AppTheme.lightTextSecondary,
            textAccent: AppTheme.lightTextAccent,
            progressTrack: AppTheme.lightProgressTrack,
          );
  }

  Color get jade => AppTheme.jade;
  Color get accent => textAccent;
  Color get gold => isDark ? Colors.white : AppTheme.tranzfaBlue;
  Color get amber => isDark ? AppTheme.sapphireSoft : AppTheme.sapphireGlow;
  Color get sapphireLink => isDark ? AppTheme.sapphireSoft : AppTheme.tranzfaBlue;
  Color get iconColor => isDark ? Colors.white : AppTheme.tranzfaBlue;
  Color get crimson => AppTheme.crimson;

  /// Metallic card-matched gradient decoration for icons across dark and light themes.
  BoxDecoration iconBadgeDecoration({
    double radius = 13,
    bool active = false,
  }) {
    if (active) {
      return BoxDecoration(
        gradient: AppTheme.brandButtonGradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.24),
          width: 1,
        ),
      );
    }
    if (isDark) {
      return BoxDecoration(
        gradient: AppTheme.darkIconGradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.14),
          width: 1,
        ),
      );
    }
    return BoxDecoration(
      color: surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: border, width: 1),
    );
  }

  LinearGradient get brandPanelGradient => AppTheme.brandPanelGradient;
  LinearGradient get brandButtonGradient => AppTheme.brandButtonGradient;
  LinearGradient get brandProgressGradient => AppTheme.brandProgressGradient;

  BoxDecoration get scaffoldDecoration => isDark
      ? const BoxDecoration(color: AppTheme.darkBg)
      : const BoxDecoration(color: AppTheme.lightBg);

  BoxDecoration cardDecoration({
    double radius = 20,
    bool highlighted = false,
    bool isTile = false,
    Color? borderColor,
  }) {
    if (highlighted) {
      return BoxDecoration(
        gradient: AppTheme.brandButtonGradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? Colors.white.withValues(alpha: 0.14),
          width: 1,
        ),
      );
    }
    return BoxDecoration(
      color: isDark ? null : (isTile ? surface : card),
      gradient: isDark
          ? (isTile ? AppTheme.darkTileGradient : AppTheme.darkSurfaceGradient)
          : null,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor ?? border, width: 1),
    );
  }

  BoxDecoration tileDecoration({
    double radius = 14,
    Color? borderColor,
  }) =>
      cardDecoration(
        radius: radius,
        isTile: true,
        borderColor: borderColor,
      );

  List<Color> get metalGradient => isDark
      ? const [
          Color(0xFF050608),
          Color(0xFF111318),
          Color(0xFF1B1E26),
        ]
      : const [
          Color(0xFF020B20),
          Color(0xFF071E4A),
          Color(0xFF0D2F6E),
        ];
}

/// Full-screen background matching the Tranzfa Dark aurora canvas or Light pure white canvas.
class TranzfaScaffoldBg extends StatelessWidget {
  final Widget child;

  const TranzfaScaffoldBg({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    return DecoratedBox(
      decoration: t.scaffoldDecoration,
      child: child,
    );
  }
}

/// Tranzfa surface card (`20px` radius, hairline border, crisp white in Light or aurora slate-violet in Dark).
class TranzfaSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final bool highlighted;
  final bool isTile;
  final Color? borderColor;

  const TranzfaSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 20,
    this.onTap,
    this.highlighted = false,
    this.isTile = false,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final box = Container(
      width: double.infinity,
      padding: padding,
      decoration: t.cardDecoration(
        radius: radius,
        highlighted: highlighted,
        isTile: isTile,
        borderColor: borderColor,
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: box,
      ),
    );
  }
}

/// Signature Royal Sapphire rounded hero card for Tranzfa balance & promo panels.
class TranzfaGradientCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  const TranzfaGradientCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 24,
  });

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: t.isDark
            ? AppTheme.darkMetalPanelGradient
            : AppTheme.brandPanelGradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: Colors.white.withValues(alpha: t.isDark ? 0.16 : 0.14),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: (t.isDark ? Colors.black : AppTheme.tranzfaNavy)
                .withValues(alpha: t.isDark ? 0.65 : 0.4),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: TranzfaOrbitalWavesPainter()),
            ),
          ),
          Padding(
            padding: padding,
            child: child,
          ),
        ],
      ),
    );
  }
}

/// 9px animated linear gradient progress indicator (`#20B89E -> #559FE9 -> #A781EF`).
class TranzfaProgressBar extends StatelessWidget {
  final double value;
  final double height;

  const TranzfaProgressBar({
    super.key,
    required this.value,
    this.height = 9,
  });

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final clamped = value.clamp(0.0, 1.0);
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: t.progressTrack,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: clamped,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              gradient: t.brandProgressGradient,
              borderRadius: BorderRadius.circular(height / 2),
            ),
          ),
        ),
      ),
    );
  }
}

/// Renders one of the vector stroke icons exported from the Tranzfa icon system.
class TranzfaSvgIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color? color;
  final String? semanticLabel;

  const TranzfaSvgIcon(
    this.name, {
    super.key,
    this.size = 20,
    this.color,
    this.semanticLabel,
  });

  static String _resolveAssetPath(String rawName) {
    final normalized = rawName.trim();
    if (normalized.isEmpty) return 'assets/icons/Ai.svg';
    if (normalized == 'yield') return 'assets/icons/Grow.svg';
    final parts = normalized
        .replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
        .split(RegExp(r'[_\-\s]+'))
        .where((p) => p.isNotEmpty)
        .map((p) => p[0].toUpperCase() + p.substring(1));
    return 'assets/icons/${parts.join()}.svg';
  }

  @override
  Widget build(BuildContext context) {
    final fallbackColor = color ?? TranzfaTokens.of(context).textAccent;
    return SvgPicture.asset(
      _resolveAssetPath(name),
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticsLabel: semanticLabel ?? name,
      colorFilter: ColorFilter.mode(fallbackColor, BlendMode.srcIn),
    );
  }
}

/// Tranzfa top navigation bar with custom back chevron SVG, 21px title, and optional trailing/call action.
class TranzfaBackHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final VoidCallback? onCall;
  final Widget? trailing;
  final bool centerTitle;
  final bool showBackButton;
  final Key? backButtonKey;
  final EdgeInsetsGeometry padding;

  const TranzfaBackHeader({
    super.key,
    required this.title,
    this.onBack,
    this.onCall,
    this.trailing,
    this.centerTitle = false,
    this.showBackButton = true,
    this.backButtonKey,
    this.padding = const EdgeInsets.fromLTRB(14, 8, 16, 8),
  });

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final handleBack = onBack ?? () => Navigator.of(context).maybePop();
    return Padding(
      padding: padding,
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            if (showBackButton) ...[
              IconButton(
                key: backButtonKey,
                onPressed: handleBack,
                tooltip: 'Back',
                padding: const EdgeInsets.all(8),
                constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                icon: TranzfaSvgIcon('back', size: 20, color: t.textAccent),
              ),
              const SizedBox(width: 4),
            ],
            Expanded(
              child: Text(
                title,
                textAlign: centerTitle ? TextAlign.center : TextAlign.left,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 21,
                  fontWeight: FontWeight.w600,
                  color: t.textPrimary,
                  letterSpacing: -0.42,
                ),
              ),
            ),
            if (trailing != null)
              trailing!
            else if (onCall != null)
              IconButton(
                onPressed: onCall,
                tooltip: 'Call & support',
                padding: const EdgeInsets.all(8),
                constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                icon: TranzfaSvgIcon('phone', size: 20, color: t.textAccent),
              )
            else if (centerTitle)
              const SizedBox(width: 38),
          ],
        ),
      ),
    );
  }
}

/// Primary 54px tri-gradient CTA (`#006455 -> #245C9F -> #6345A1`, radius `14`) backed by [ElevatedButton].
class TranzfaPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final Color? backgroundColor;
  final String? iconName;
  final bool trailingArrow;
  final double height;

  const TranzfaPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.backgroundColor,
    this.iconName,
    this.trailingArrow = false,
    this.height = 54,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !isLoading;
    final useSolid = backgroundColor != null;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: enabled || isLoading ? 1.0 : 0.45,
      child: Container(
        width: double.infinity,
        height: height,
        decoration: BoxDecoration(
          color: useSolid ? backgroundColor : null,
          gradient: useSolid ? null : AppTheme.brandButtonGradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            if (enabled)
              BoxShadow(
                color: AppTheme.emerald.withValues(alpha: 0.24),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
          ],
        ),
        child: ElevatedButton(
          onPressed: enabled ? onPressed : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          child: isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2.2,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (iconName != null) ...[
                      TranzfaSvgIcon(iconName!, size: 18, color: Colors.white),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (trailingArrow) ...[
                      const SizedBox(width: 8),
                      const TranzfaSvgIcon('arrow', size: 16, color: Colors.white),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// Secondary outlined surface button for Tranzfa secondary CTAs (`radius: 14`).
class TranzfaSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final String? iconName;
  final Color? textColor;
  final double height;

  const TranzfaSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.iconName,
    this.textColor,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final fg = textColor ?? t.textAccent;
    return Container(
      width: double.infinity,
      height: height,
      decoration: t.isDark
          ? BoxDecoration(
              gradient: AppTheme.darkTileGradient,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: t.navBorder, width: 1),
            )
          : null,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: t.isDark ? Colors.transparent : t.card,
          foregroundColor: fg,
          side: t.isDark
              ? BorderSide.none
              : BorderSide(color: t.border, width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (iconName != null) ...[
              TranzfaSvgIcon(iconName!, size: 18, color: fg),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tranzfa pill rail switcher (`height: 44`, `radius: 14`, active tab filled with brand gradient).
class TranzfaSegmentedTabs extends StatelessWidget {
  final List<String> tabs;
  final List<String>? iconNames;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const TranzfaSegmentedTabs({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onChanged,
    this.iconNames,
  });

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: t.cardDecoration(radius: 14),
      child: Row(
        children: List.generate(tabs.length, (i) {
          final active = i == selectedIndex;
          final fg = active ? Colors.white : (t.isDark ? t.textAccent : t.textMuted);
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: active ? AppTheme.brandButtonGradient : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (iconNames != null && i < iconNames!.length) ...[
                      TranzfaSvgIcon(
                        iconNames![i],
                        size: 14,
                        color: fg,
                      ),
                      const SizedBox(width: 5),
                    ],
                    Flexible(
                      child: Text(
                        tabs[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                          color: fg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Minimalistic metallic/wireframe EMV chip icon for Tranzfa payment cards.
class TranzfaEmvChip extends StatelessWidget {
  final double width;
  final double height;

  const TranzfaEmvChip({
    super.key,
    this.width = 28,
    this.height = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.72),
          width: 1.2,
        ),
        color: Colors.white.withValues(alpha: 0.08),
      ),
      child: CustomPaint(painter: _EmvChipLinesPainter()),
    );
  }
}

class _EmvChipLinesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.72)
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;

    canvas.drawLine(Offset(0, size.height * 0.34), Offset(size.width, size.height * 0.34), p);
    canvas.drawLine(Offset(0, size.height * 0.67), Offset(size.width, size.height * 0.67), p);
    canvas.drawLine(Offset(size.width * 0.34, 0), Offset(size.width * 0.34, size.height), p);
    canvas.drawLine(Offset(size.width * 0.67, 0), Offset(size.width * 0.67, size.height), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Signature Tranzfa Card surface for Light & Dark themes.
class TranzfaMetalCard extends StatelessWidget {
  final String holderName;
  final String last4;
  final String tierLabel;
  final String brandLabel;
  final bool showChip;
  final bool revealFullNumber;
  final String? fullNumber;
  final String? expiry;
  final bool isFrozen;
  final VoidCallback? onTap;
  final double? width;

  const TranzfaMetalCard({
    super.key,
    required this.holderName,
    required this.last4,
    this.tierLabel = 'VIRTUAL',
    this.brandLabel = 'VISA',
    this.showChip = true,
    this.revealFullNumber = false,
    this.fullNumber,
    this.expiry,
    this.isFrozen = false,
    this.onTap,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final numberText = revealFullNumber && fullNumber != null && fullNumber!.isNotEmpty
        ? fullNumber!
        : '••••  ••••  ••••  $last4';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        padding: EdgeInsets.symmetric(
          horizontal: 20,
          vertical: showChip ? 20 : 16,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            colors: isFrozen
                ? const [Color(0xFF283546), Color(0xFF1F2735), Color(0xFF332135)]
                : t.metalGradient,
            begin: const Alignment(-0.7, -0.9),
            end: const Alignment(0.85, 0.9),
          ),
          border: Border.all(
            color: isFrozen
                ? t.crimson.withValues(alpha: 0.65)
                : AppTheme.darkMetalBorder,
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: TranzfaOrbitalWavesPainter(opacity: 0.1),
                ),
              ),
            ),
            Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TranzfaMark(size: 24),
                    SizedBox(width: 8),
                    Text(
                      'tranzfa',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isFrozen)
                        Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.crimson.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'FROZEN',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: Color(0xFFFFB4B4),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      Flexible(
                        child: Text(
                          tierLabel.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: showChip ? 16 : 14),
            if (showChip) ...[
              const TranzfaEmvChip(),
              const SizedBox(height: 16),
            ],
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                numberText,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 1.1,
                ),
              ),
            ),
            SizedBox(height: showChip ? 16 : 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    holderName.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      color: AppTheme.darkTextSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  brandLabel.toUpperCase(),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
          ],
        ),
          ],
        ),
      ),
    );
  }
}

/// Floating pill 4-tab navigation bar (`Home`, `Transfer`, `Global`, `Menu`).
class TranzfaHomeNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onSelect;

  const TranzfaHomeNavBar({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  static const _items = [
    ('Home', 'home'),
    ('Transfer', 'transfer'),
    ('Global', 'global'),
    ('Menu', 'menu'),
  ];

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: t.isDark ? null : t.card,
            gradient: t.isDark ? AppTheme.darkSurfaceGradient : null,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: t.navBorder, width: 1),
            boxShadow: t.isDark
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: AppTheme.lightTextPrimary.withValues(alpha: 0.06),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: Row(
            children: List.generate(_items.length, (index) {
              final active = index == currentIndex;
              final item = _items[index];
              final activeColor =
                  t.isDark ? Colors.white : AppTheme.tranzfaBlue;
              final inactiveColor = t.textMuted;
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: active,
                  label: item.$1,
                  child: Tooltip(
                    message: item.$1,
                    child: InkWell(
                      onTap: () => onSelect(index),
                      borderRadius: BorderRadius.circular(16),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                        decoration: BoxDecoration(
                          gradient: active
                              ? (t.isDark ? AppTheme.darkIconGradient : null)
                              : null,
                          color: active && !t.isDark
                              ? AppTheme.tranzfaIce
                              : null,
                          border: active
                              ? Border.all(
                                  color: t.isDark
                                      ? Colors.white.withValues(alpha: 0.24)
                                      : AppTheme.tranzfaBlue.withValues(alpha: 0.35),
                                )
                              : null,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (index == 1)
                              TranzfaSlimLogoIcon(
                                size: 20,
                                color: active ? activeColor : inactiveColor,
                              )
                            else if (index == 2)
                              Icon(
                                Iconsax.global,
                                size: 20,
                                color: active ? activeColor : inactiveColor,
                              )
                            else if (index == 3)
                              TranzfaUniqueMenuIcon(
                                size: 20,
                                color: active ? activeColor : inactiveColor,
                              )
                            else
                              TranzfaSvgIcon(
                                item.$2,
                                size: 20,
                                color: active ? activeColor : inactiveColor,
                                semanticLabel: item.$1,
                              ),
                            const SizedBox(height: 3),
                            Text(
                              item.$1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: active ? activeColor : inactiveColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// Owns a [TextEditingController] for the lifetime of its mounted widget tree
/// (such as inside a modal bottom sheet), disposing it only once the modal
/// route finishes unmounting.
class TranzfaTextControllerScope extends StatefulWidget {
  final String initialText;
  final Widget Function(BuildContext context, TextEditingController controller)
      builder;

  const TranzfaTextControllerScope({
    super.key,
    this.initialText = '',
    required this.builder,
  });

  @override
  State<TranzfaTextControllerScope> createState() =>
      _TranzfaTextControllerScopeState();
}

class _TranzfaTextControllerScopeState
    extends State<TranzfaTextControllerScope> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}

/// Runs [onDispose] only after the wrapped modal or dialog route finishes
/// unmounting, avoiding premature controller disposal during close animations.
class TranzfaModalDisposalScope extends StatefulWidget {
  final VoidCallback onDispose;
  final Widget child;

  const TranzfaModalDisposalScope({
    super.key,
    required this.onDispose,
    required this.child,
  });

  @override
  State<TranzfaModalDisposalScope> createState() =>
      _TranzfaModalDisposalScopeState();
}

class _TranzfaModalDisposalScopeState extends State<TranzfaModalDisposalScope> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Borderless orbital arc watermark for Tranzfa cards and hero surfaces.
class TranzfaOrbitalWavesPainter extends CustomPainter {
  final double opacity;

  const TranzfaOrbitalWavesPainter({this.opacity = 0.1});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final glowPaint = Paint()
      ..color = AppTheme.sapphireGlow.withValues(alpha: opacity * 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    final rimPaint = Paint()
      ..color = Colors.white.withValues(alpha: opacity * 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;

    final dotPaint = Paint()
      ..color = Colors.white.withValues(alpha: opacity * 1.4)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(w * 0.92, h * 0.16), w * 0.28, glowPaint);
    canvas.drawCircle(Offset(w * 0.92, h * 0.16), w * 0.44, rimPaint);
    canvas.drawCircle(Offset(w * 0.68, h * 0.24), 2.5, dotPaint);
  }

  @override
  bool shouldRepaint(covariant TranzfaOrbitalWavesPainter oldDelegate) =>
      oldDelegate.opacity != opacity;
}

/// Tranzfa Creative 04 ("Chiseled 'TZ' Interlock") vector brand mark for headers, cards, and onboarding.
class TranzfaMark extends StatelessWidget {
  final double size;
  final bool goldOrbit;
  final bool showContainer;

  const TranzfaMark({
    super.key,
    this.size = 32,
    this.goldOrbit = false,
    this.showContainer = true,
  });

  @override
  Widget build(BuildContext context) {
    final paintChild = CustomPaint(
      painter: _TranzfaMarkPainter(goldOrbit: goldOrbit),
    );
    if (!showContainer) {
      return SizedBox(width: size, height: size, child: paintChild);
    }
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.08),
      decoration: BoxDecoration(
        gradient: goldOrbit
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1A1409), Color(0xFF0A0803)],
              )
            : AppTheme.brandPanelGradient,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: goldOrbit
              ? const Color(0xFFE6C66A).withValues(alpha: 0.65)
              : Colors.white.withValues(alpha: 0.24),
          width: 1,
        ),
      ),
      child: paintChild,
    );
  }
}

class _TranzfaMarkPainter extends CustomPainter {
  final bool goldOrbit;

  const _TranzfaMarkPainter({this.goldOrbit = false});

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 150.0;
    final sy = size.height / 150.0;

    Offset p(double x, double y) => Offset(x * sx, y * sy);

    final hiColors = goldOrbit
        ? const [Color(0xFF7EC2FF), Color(0xFF1676D2), Color(0xFF00468C)]
        : const [Color(0xFF64B5FF), Color(0xFF0E76C7), Color(0xFF004B96)];
    final midColors = goldOrbit
        ? const [Color(0xFF4799EB), Color(0xFF00529B)]
        : const [Color(0xFF2B84DB), Color(0xFF00529B)];
    const deepColor = Color(0xFF032654);
    final orbitFrontColors = goldOrbit
        ? const [Color(0xFFFCE39C), Color(0xFFD4AF56)]
        : const [Color(0xFF3BF2B8), Color(0xFF14C38E)];
    final orbitBackColor =
        goldOrbit ? const Color(0xFF8F6F22) : const Color(0xFF097A57);

    // 1. Back Orbital Arc (behind upper-right T-Z junction)
    final backOrbit = Path()
      ..moveTo(95 * sx, 27 * sy)
      ..cubicTo(119 * sx, 16 * sy, 140 * sx, 17 * sy, 142 * sx, 29 * sy)
      ..cubicTo(143 * sx, 38 * sy, 132 * sx, 51 * sy, 116 * sx, 62 * sy)
      ..lineTo(112 * sx, 54 * sy)
      ..cubicTo(125 * sx, 45 * sy, 132 * sx, 35 * sy, 131 * sx, 29 * sy)
      ..cubicTo(130 * sx, 23 * sy, 115 * sx, 23 * sy, 95 * sx, 31 * sy)
      ..close();
    canvas.drawPath(
      backOrbit,
      Paint()..color = orbitBackColor.withValues(alpha: 0.94),
    );

    // 2. Back Shadowed Stem
    final deepStem = Path()
      ..moveTo(46 * sx, 46 * sy)
      ..lineTo(74 * sx, 46 * sy)
      ..lineTo(54 * sx, 114 * sy)
      ..lineTo(34 * sx, 128 * sy)
      ..close();
    canvas.drawPath(deepStem, Paint()..color = deepColor);

    // 3. Front Swept 'T' Wing
    final hiPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: hiColors,
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromPoints(p(18, 22), p(128, 112)));
    final topTWing = Path()
      ..moveTo(16 * sx, 44 * sy)
      ..lineTo(29 * sx, 24 * sy)
      ..lineTo(118 * sx, 24 * sy)
      ..lineTo(100 * sx, 44 * sy)
      ..close();
    canvas.drawPath(topTWing, hiPaint);

    // 4. Interlocked Forward 'Z' Ribbon Stepping Down-Right
    final midPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: midColors,
      ).createShader(Rect.fromPoints(p(35, 28), p(112, 128)));
    final midZRibbon = Path()
      ..moveTo(62 * sx, 44 * sy)
      ..lineTo(118 * sx, 44 * sy)
      ..lineTo(84 * sx, 84 * sy)
      ..lineTo(120 * sx, 84 * sy)
      ..lineTo(106 * sx, 104 * sy)
      ..lineTo(46 * sx, 104 * sy)
      ..lineTo(82 * sx, 64 * sy)
      ..lineTo(52 * sx, 64 * sy)
      ..close();
    canvas.drawPath(midZRibbon, midPaint);

    // 5. Lower Corner Chisel Point
    final bottomChisel = Path()
      ..moveTo(46 * sx, 104 * sy)
      ..lineTo(70 * sx, 104 * sy)
      ..lineTo(42 * sx, 132 * sy)
      ..lineTo(34 * sx, 126 * sy)
      ..close();
    canvas.drawPath(bottomChisel, hiPaint);

    // 6. Front Sweeping Orbit Ring
    final orbPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: orbitFrontColors,
      ).createShader(Rect.fromPoints(p(16, 104), p(136, 28)));
    final frontOrbit = Path()
      ..moveTo(12 * sx, 96 * sy)
      ..cubicTo(12 * sx, 109 * sy, 38 * sx, 112 * sy, 72 * sx, 97 * sy)
      ..cubicTo(108 * sx, 81 * sy, 136 * sx, 53 * sy, 142 * sx, 31 * sy)
      ..cubicTo(144 * sx, 23 * sy, 138 * sx, 18 * sy, 127 * sx, 20 * sy)
      ..cubicTo(134 * sx, 22 * sy, 138 * sx, 28 * sy, 134 * sx, 37 * sy)
      ..cubicTo(124 * sx, 55 * sy, 95 * sx, 79 * sy, 62 * sx, 93 * sy)
      ..cubicTo(34 * sx, 104 * sy, 19 * sx, 101 * sy, 18 * sx, 91 * sy)
      ..cubicTo(17 * sx, 85 * sy, 21 * sx, 79 * sy, 30 * sx, 73 * sy)
      ..cubicTo(19 * sx, 80 * sy, 12 * sx, 89 * sy, 12 * sx, 96 * sy)
      ..close();
    canvas.drawPath(frontOrbit, orbPaint);
  }

  @override
  bool shouldRepaint(covariant _TranzfaMarkPainter oldDelegate) =>
      oldDelegate.goldOrbit != goldOrbit;
}

/// Smaller, lighter, slimmer wireframe version of the Chiseled 'TZ' Interlock mark
/// designed cleanly for navigation items such as the Transfer tab.
class TranzfaSlimLogoIcon extends StatelessWidget {
  final double size;
  final Color color;

  const TranzfaSlimLogoIcon({
    super.key,
    this.size = 20,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _TranzfaSlimLogoPainter(color)),
    );
  }
}

class _TranzfaSlimLogoPainter extends CustomPainter {
  final Color color;

  const _TranzfaSlimLogoPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 24.0;
    final sy = size.height / 24.0;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Swept Chiseled 'T' top wing
    final wing = Path()
      ..moveTo(3.2 * sx, 6.8 * sy)
      ..lineTo(5.2 * sx, 4.0 * sy)
      ..lineTo(18.8 * sx, 4.0 * sy)
      ..lineTo(16.2 * sx, 6.8 * sy)
      ..close();
    canvas.drawPath(wing, stroke);

    // Interlocked 'Z' step + diagonal chisel stem
    final tzInterlock = Path()
      ..moveTo(10.0 * sx, 6.8 * sy)
      ..lineTo(18.8 * sx, 6.8 * sy)
      ..lineTo(13.2 * sx, 13.4 * sy)
      ..lineTo(19.0 * sx, 13.4 * sy)
      ..lineTo(16.6 * sx, 16.4 * sy)
      ..lineTo(7.4 * sx, 16.4 * sy)
      ..lineTo(13.0 * sx, 10.0 * sy)
      ..moveTo(8.4 * sx, 16.4 * sy)
      ..lineTo(6.2 * sx, 20.4 * sy)
      ..moveTo(9.4 * sx, 6.8 * sy)
      ..lineTo(7.6 * sx, 13.2 * sy);
    canvas.drawPath(tzInterlock, stroke);

    // Sleek slim orbital swoosh arc
    final orbit = Path()
      ..moveTo(2.4 * sx, 15.6 * sy)
      ..cubicTo(4.0 * sx, 18.2 * sy, 11.4 * sx, 17.4 * sy, 16.8 * sx, 13.6 * sy)
      ..cubicTo(20.6 * sx, 10.8 * sy, 22.0 * sx, 7.2 * sy, 20.6 * sx, 5.2 * sy);
    canvas.drawPath(orbit, stroke);
  }

  @override
  bool shouldRepaint(covariant _TranzfaSlimLogoPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Unique staggered geometric Menu emblem replacing generic 4-box grids.
class TranzfaUniqueMenuIcon extends StatelessWidget {
  final double size;
  final Color color;

  const TranzfaUniqueMenuIcon({
    super.key,
    this.size = 20,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _TranzfaUniqueMenuPainter(color)),
    );
  }
}

class _TranzfaUniqueMenuPainter extends CustomPainter {
  final Color color;

  const _TranzfaUniqueMenuPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 24.0;
    final sy = size.height / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(3.2 * sx, 3.4 * sy, 7.6 * sx, 7.6 * sy),
        Radius.circular(2.4 * sx),
      ),
      paint,
    );
    canvas.drawLine(
      Offset(13.8 * sx, 5.2 * sy),
      Offset(20.6 * sx, 5.2 * sy),
      paint,
    );
    canvas.drawLine(
      Offset(13.8 * sx, 9.2 * sy),
      Offset(18.2 * sx, 9.2 * sy),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(3.2 * sx, 13.8 * sy, 11.4 * sx, 6.8 * sy),
        Radius.circular(3.0 * sx),
      ),
      paint,
    );
    canvas.drawCircle(Offset(18.6 * sx, 17.2 * sy), 2.1 * sx, paint);
  }

  @override
  bool shouldRepaint(covariant _TranzfaUniqueMenuPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Photo-first user avatar displaying the customer's picture when uploaded or a
/// human silhouette placeholder instead of plain initial letters.
class TranzfaProfileAvatar extends StatelessWidget {
  final double size;
  final Uint8List? avatarBytes;
  final VoidCallback? onTap;
  final bool showCameraBadge;
  final double borderRadius;

  const TranzfaProfileAvatar({
    super.key,
    this.size = 42,
    this.avatarBytes,
    this.onTap,
    this.showCameraBadge = false,
    this.borderRadius = 14,
  });

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final hasPhoto = avatarBytes != null && avatarBytes!.isNotEmpty;

    final avatarBox = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: hasPhoto
            ? null
            : (t.isDark
                ? AppTheme.darkIconGradient
                : AppTheme.brandButtonGradient),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.24),
          width: 1.1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasPhoto
          ? Image.memory(
              avatarBytes!,
              fit: BoxFit.cover,
              width: size,
              height: size,
            )
          : Center(
              child: Icon(
                Iconsax.user,
                color: Colors.white,
                size: size * 0.48,
              ),
            ),
    );

    final widgetWithBadge = Stack(
      clipBehavior: Clip.none,
      children: [
        avatarBox,
        if (showCameraBadge)
          Positioned(
            right: -3,
            bottom: -3,
            child: Container(
              width: size * 0.34,
              height: size * 0.34,
              decoration: BoxDecoration(
                gradient: AppTheme.brandButtonGradient,
                shape: BoxShape.circle,
                border: Border.all(
                  color: t.isDark ? Colors.black : Colors.white,
                  width: 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: Icon(
                Iconsax.camera,
                size: size * 0.17,
                color: Colors.white,
              ),
            ),
          ),
      ],
    );

    if (onTap == null) return widgetWithBadge;
    return GestureDetector(onTap: onTap, child: widgetWithBadge);
  }
}

/// Floating Tranzfa AI orb hovering cleanly above the bottom navigation pill.
class TranzfaFloatingAiButton extends StatelessWidget {
  final VoidCallback? onTap;
  final bool aboveNavBar;

  const TranzfaFloatingAiButton({
    super.key,
    this.onTap,
    this.aboveNavBar = true,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: aboveNavBar ? 4 : 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('tranzfaFloatingAiBtn'),
          onTap: onTap ??
              () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AiAssistantScreen(),
                    ),
                  ),
          borderRadius: BorderRadius.circular(28),
          child: Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              gradient: AppTheme.brandButtonGradient,
              borderRadius: BorderRadius.circular(25),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.26),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.tranzfaNavy.withValues(alpha: 0.24),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TranzfaSvgIcon(
                  'ai',
                  size: 18,
                  color: Colors.white,
                  semanticLabel: 'Tranzfa AI',
                ),
                SizedBox(width: 6),
                Text(
                  'AI',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
