import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import '../services/VtuService.dart';
import '../theme/AppTheme.dart';

/// Recognized Nigerian telecom, cable TV, and electricity utility brands.
enum VtuBrandIdentity {
  mtn,
  airtel,
  glo,
  nineMobile,
  smile,
  spectranet,
  dstv,
  gotv,
  startimes,
  showmax,
  ikedc,
  ekedc,
  aedc,
  ibedc,
  eedc,
  phed,
  kedco,
  kaedco,
  jed,
  bedc,
  yedc,
  abaPower,
  generic,
}

/// Circular brand logo widget for telecom networks, Cable TV, and Power DisCos.
class VtuBrandLogo extends StatelessWidget {
  final String name;
  final String code;
  final String imageUrl;
  final VtuCategory? category;
  final double size;
  final bool showBorder;

  const VtuBrandLogo({
    super.key,
    required this.name,
    this.code = '',
    this.imageUrl = '',
    this.category,
    this.size = 40,
    this.showBorder = false,
  });

  factory VtuBrandLogo.fromProvider(
    VtuProvider provider, {
    Key? key,
    double size = 40,
    bool showBorder = false,
  }) {
    return VtuBrandLogo(
      key: key,
      name: provider.name,
      code: provider.code,
      imageUrl: provider.iconAsset,
      category: provider.category,
      size: size,
      showBorder: showBorder,
    );
  }

  factory VtuBrandLogo.fromBill({
    Key? key,
    required String title,
    String subtitle = '',
    String category = '',
    double size = 40,
    bool showBorder = false,
  }) {
    final lowerCat = category.trim().toLowerCase();
    VtuCategory? parsedCategory;
    if (lowerCat.contains('airtime')) {
      parsedCategory = VtuCategory.airtime;
    } else if (lowerCat.contains('data')) {
      parsedCategory = VtuCategory.data;
    } else if (lowerCat.contains('electric') || lowerCat.contains('power')) {
      parsedCategory = VtuCategory.electricity;
    } else if (lowerCat.contains('cable') || lowerCat.contains('tv')) {
      parsedCategory = VtuCategory.cableTv;
    }

    return VtuBrandLogo(
      key: key,
      name: '$title $subtitle'.trim(),
      code: title,
      category: parsedCategory,
      size: size,
      showBorder: showBorder,
    );
  }

  static VtuBrandIdentity resolveBrand({
    String code = '',
    String name = '',
  }) {
    final normalized = '${code.trim()} ${name.trim()}'
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();
    final compact = normalized.replaceAll(' ', '');

    if (compact.contains('mtn')) return VtuBrandIdentity.mtn;
    if (compact.contains('airtel')) return VtuBrandIdentity.airtel;
    if (compact.contains('glo')) return VtuBrandIdentity.glo;
    if (compact.contains('9mobile') ||
        compact.contains('ninemobile') ||
        compact.contains('t2mobile') ||
        compact.contains('etisalat')) {
      return VtuBrandIdentity.nineMobile;
    }
    if (compact.contains('smile')) return VtuBrandIdentity.smile;
    if (compact.contains('spectranet')) return VtuBrandIdentity.spectranet;
    if (compact.contains('dstv')) return VtuBrandIdentity.dstv;
    if (compact.contains('gotv')) return VtuBrandIdentity.gotv;
    if (compact.contains('startimes')) return VtuBrandIdentity.startimes;
    if (compact.contains('showmax')) return VtuBrandIdentity.showmax;
    if (compact.contains('ikedc') || compact.contains('ikeja')) {
      return VtuBrandIdentity.ikedc;
    }
    if (compact.contains('ekedc') ||
        compact.contains('ekedp') ||
        compact.contains('eko')) {
      return VtuBrandIdentity.ekedc;
    }
    // Check Kaduna (KAEDCO) before Abuja (AEDC) because 'kaedco' contains 'aedc'.
    if (compact.contains('kaedco') || compact.contains('kaduna')) {
      return VtuBrandIdentity.kaedco;
    }
    if (compact.contains('aedc') || compact.contains('abuja')) {
      return VtuBrandIdentity.aedc;
    }
    // Check Ibadan (IBEDC) before Benin (BEDC) because 'ibedc' contains 'bedc'.
    if (compact.contains('ibedc') || compact.contains('ibadan')) {
      return VtuBrandIdentity.ibedc;
    }
    if (compact.contains('eedc') || compact.contains('enugu')) {
      return VtuBrandIdentity.eedc;
    }
    if (compact.contains('phed') ||
        compact.contains('phedc') ||
        compact.contains('portharcourt') ||
        compact.contains('phc')) {
      return VtuBrandIdentity.phed;
    }
    if (compact.contains('kedco') || compact.contains('kano')) {
      return VtuBrandIdentity.kedco;
    }
    if (compact.contains('jed') ||
        compact.contains('jedc') ||
        compact.contains('jedplc') ||
        compact.contains('jos')) {
      return VtuBrandIdentity.jed;
    }
    if (compact.contains('bedc') || compact.contains('benin')) {
      return VtuBrandIdentity.bedc;
    }
    if (compact.contains('yedc') || compact.contains('yola')) {
      return VtuBrandIdentity.yedc;
    }
    if (compact.contains('abapower') ||
        compact.contains('abaelectric') ||
        compact.contains('aple') ||
        compact.contains('geometric') ||
        RegExp(r'\baba\b').hasMatch(normalized)) {
      return VtuBrandIdentity.abaPower;
    }
    return VtuBrandIdentity.generic;
  }

  static String? discoAssetPath(VtuBrandIdentity brand) {
    switch (brand) {
      case VtuBrandIdentity.ikedc:
        return 'assets/logos/discos/Ikedc.png';
      case VtuBrandIdentity.ekedc:
        return 'assets/logos/discos/Ekedc.png';
      case VtuBrandIdentity.aedc:
        return 'assets/logos/discos/Aedc.png';
      case VtuBrandIdentity.ibedc:
        return 'assets/logos/discos/Ibedc.png';
      case VtuBrandIdentity.eedc:
        return 'assets/logos/discos/Eedc.png';
      case VtuBrandIdentity.phed:
        return 'assets/logos/discos/Phed.png';
      case VtuBrandIdentity.kedco:
        return 'assets/logos/discos/Kedco.png';
      case VtuBrandIdentity.kaedco:
        return 'assets/logos/discos/Kaedco.png';
      case VtuBrandIdentity.jed:
        return 'assets/logos/discos/Jed.png';
      case VtuBrandIdentity.bedc:
        return 'assets/logos/discos/Bedc.png';
      case VtuBrandIdentity.yedc:
        return 'assets/logos/discos/Yedc.png';
      case VtuBrandIdentity.abaPower:
        return 'assets/logos/discos/AbaPower.png';
      default:
        return null;
    }
  }

  static Color brandAccentColor({
    String code = '',
    String name = '',
    VtuCategory? category,
  }) {
    final brand = resolveBrand(code: code, name: name);
    switch (brand) {
      case VtuBrandIdentity.mtn:
        return const Color(0xFFFFCC00);
      case VtuBrandIdentity.airtel:
        return const Color(0xFFE40000);
      case VtuBrandIdentity.glo:
        return const Color(0xFF00A859);
      case VtuBrandIdentity.nineMobile:
        return const Color(0xFF9ACA3C);
      case VtuBrandIdentity.smile:
        return const Color(0xFF6CC24A);
      case VtuBrandIdentity.spectranet:
        return const Color(0xFF0077C8);
      case VtuBrandIdentity.dstv:
        return const Color(0xFF0072CE);
      case VtuBrandIdentity.gotv:
        return const Color(0xFF00A651);
      case VtuBrandIdentity.startimes:
        return const Color(0xFFF37021);
      case VtuBrandIdentity.showmax:
        return const Color(0xFFE6007E);
      case VtuBrandIdentity.ikedc:
        return const Color(0xFFEA580C);
      case VtuBrandIdentity.ekedc:
        return const Color(0xFF0284C7);
      case VtuBrandIdentity.aedc:
        return const Color(0xFF059669);
      case VtuBrandIdentity.ibedc:
        return const Color(0xFFD97706);
      case VtuBrandIdentity.eedc:
        return const Color(0xFF2563EB);
      case VtuBrandIdentity.phed:
        return const Color(0xFF0D9488);
      case VtuBrandIdentity.kedco:
        return const Color(0xFF16A34A);
      case VtuBrandIdentity.kaedco:
        return const Color(0xFF0891B2);
      case VtuBrandIdentity.jed:
        return const Color(0xFF7C3AED);
      case VtuBrandIdentity.bedc:
        return const Color(0xFFDB2777);
      case VtuBrandIdentity.yedc:
        return const Color(0xFF4F46E5);
      case VtuBrandIdentity.abaPower:
        return const Color(0xFFDC2626);
      case VtuBrandIdentity.generic:
        switch (category) {
          case VtuCategory.electricity:
            return AppTheme.tranzfaCyan;
          case VtuCategory.cableTv:
            return const Color(0xFF0072CE);
          case VtuCategory.airtime:
          case VtuCategory.data:
          case null:
            return AppTheme.emeraldAccent;
        }
    }
  }

  bool get _hasNetworkImageUrl {
    final url = imageUrl.trim().toLowerCase();
    return url.startsWith('https://');
  }

  @override
  Widget build(BuildContext context) {
    final brand = resolveBrand(code: code, name: name);
    final accent = brandAccentColor(code: code, name: name, category: category);

    final hasWhiteMedallion =
        brand == VtuBrandIdentity.gotv || discoAssetPath(brand) != null;
    final borderColor = showBorder
        ? accent
        : (hasWhiteMedallion
            ? const Color(0xFFCBD5E1)
            : Colors.white.withValues(alpha: 0.14));

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: borderColor,
          width: showBorder ? 2 : 1,
        ),
        boxShadow: showBorder
            ? [
                BoxShadow(
                  color: accent.withValues(alpha: 0.3),
                  blurRadius: 8,
                  spreadRadius: 0.5,
                ),
              ]
            : null,
      ),
      child: ClipOval(
        child: SizedBox(
          width: size,
          height: size,
          child: _hasNetworkImageUrl
              ? Image.network(
                  imageUrl.trim(),
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return _buildVectorBrandMark(brand, accent);
                  },
                  errorBuilder: (_, __, ___) =>
                      _buildVectorBrandMark(brand, accent),
                )
              : _buildVectorBrandMark(brand, accent),
        ),
      ),
    );
  }

  Widget _buildVectorBrandMark(VtuBrandIdentity brand, Color accent) {
    switch (brand) {
      case VtuBrandIdentity.mtn:
        return Container(
          color: const Color(0xFFFFCC00),
          child: CustomPaint(
            painter: _MtnOvalPainter(),
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(size * 0.2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'MTN',
                    style: TextStyle(
                      color: const Color(0xFF101820),
                      fontSize: size * 0.34,
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                      letterSpacing: 0.4,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

      case VtuBrandIdentity.airtel:
        return Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              colors: [Color(0xFFFF2B2B), Color(0xFFE40000), Color(0xFFB50000)],
              center: Alignment(-0.25, -0.3),
              radius: 1.0,
            ),
          ),
          child: CustomPaint(
            painter: _AirtelWavePainter(),
            child: Align(
              alignment: const Alignment(0, 0.48),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: size * 0.14),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'airtel',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: size * 0.26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

      case VtuBrandIdentity.glo:
        return Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              colors: [Color(0xFF5CE08B), Color(0xFF00A859), Color(0xFF006837)],
              center: Alignment(-0.3, -0.35),
              radius: 1.05,
            ),
          ),
          child: CustomPaint(
            painter: _GloHighlightPainter(),
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(size * 0.18),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'glo',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: size * 0.4,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.4,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

      case VtuBrandIdentity.nineMobile:
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF006341), Color(0xFF042B1F)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Padding(
            padding: EdgeInsets.all(size * 0.14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '9',
                          style: TextStyle(
                            color: const Color(0xFF9ACA3C),
                            fontSize: size * 0.42,
                            fontWeight: FontWeight.w900,
                            height: 0.95,
                          ),
                        ),
                        Text(
                          'mobile',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: size * 0.2,
                            fontWeight: FontWeight.w700,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

      case VtuBrandIdentity.smile:
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF7AD456), Color(0xFF4BA62B)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(size * 0.16),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'smile',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: size * 0.3,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
        );

      case VtuBrandIdentity.spectranet:
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF0095E8), Color(0xFF00579B)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(size * 0.16),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'SP',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: size * 0.36,
                    fontWeight: FontWeight.w900,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
        );

      case VtuBrandIdentity.dstv:
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF0095DA), Color(0xFF00549F)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: CustomPaint(
            painter: _DstvArcPainter(),
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(size * 0.16),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'DStv',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: size * 0.32,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.3,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

      case VtuBrandIdentity.gotv:
        return Container(
          color: Colors.white,
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(size * 0.15),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: RichText(
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: size * 0.33,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                    children: const [
                      TextSpan(
                        text: 'GO',
                        style: TextStyle(color: Color(0xFF00A651)),
                      ),
                      TextSpan(
                        text: 'tv',
                        style: TextStyle(color: Color(0xFFED1C24)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

      case VtuBrandIdentity.startimes:
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFFF8A33), Color(0xFFF37021)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: CustomPaint(
            painter: _StarPainter(),
            child: Align(
              alignment: const Alignment(0, 0.56),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: size * 0.1),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'StarTimes',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: size * 0.2,
                      fontWeight: FontWeight.w800,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

      case VtuBrandIdentity.showmax:
        return Container(
          color: const Color(0xFF11131A),
          child: CustomPaint(
            painter: _ShowmaxArcPainter(),
            child: Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: size * 0.12),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'showmax',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: size * 0.21,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

      case VtuBrandIdentity.ikedc:
      case VtuBrandIdentity.ekedc:
      case VtuBrandIdentity.aedc:
      case VtuBrandIdentity.ibedc:
      case VtuBrandIdentity.eedc:
      case VtuBrandIdentity.phed:
      case VtuBrandIdentity.kedco:
      case VtuBrandIdentity.kaedco:
      case VtuBrandIdentity.jed:
      case VtuBrandIdentity.bedc:
      case VtuBrandIdentity.yedc:
      case VtuBrandIdentity.abaPower:
        return _buildDiscoBadge(brand, accent);

      case VtuBrandIdentity.generic:
        return _buildGenericBadge(accent);
    }
  }

  Widget _buildDiscoBadge(VtuBrandIdentity brand, Color accent) {
    final assetPath = discoAssetPath(brand);
    if (assetPath != null) {
      return Container(
        color: Colors.white,
        padding: EdgeInsets.all(size * 0.08),
        child: Center(
          child: Image.asset(
            assetPath,
            width: size,
            height: size,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) =>
                _buildDiscoVectorFallback(brand, accent),
          ),
        ),
      );
    }
    return _buildDiscoVectorFallback(brand, accent);
  }

  Widget _buildDiscoVectorFallback(VtuBrandIdentity brand, Color accent) {
    final shortCode = _discoShortCode(brand);
    final darker = Color.lerp(accent, Colors.black, 0.35) ?? accent;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accent, darker],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: CustomPaint(
        painter: _LightningBoltPainter(),
        child: Align(
          alignment: const Alignment(0, 0.5),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: size * 0.14),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                shortCode,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: size * 0.26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.2,
                  height: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _discoShortCode(VtuBrandIdentity brand) {
    switch (brand) {
      case VtuBrandIdentity.ikedc:
        return 'IE';
      case VtuBrandIdentity.ekedc:
        return 'EKEDC';
      case VtuBrandIdentity.aedc:
        return 'AEDC';
      case VtuBrandIdentity.ibedc:
        return 'IBEDC';
      case VtuBrandIdentity.eedc:
        return 'EEDC';
      case VtuBrandIdentity.phed:
        return 'PHED';
      case VtuBrandIdentity.kedco:
        return 'KEDCO';
      case VtuBrandIdentity.kaedco:
        return 'KAEDCO';
      case VtuBrandIdentity.jed:
        return 'JED';
      case VtuBrandIdentity.bedc:
        return 'BEDC';
      case VtuBrandIdentity.yedc:
        return 'YEDC';
      case VtuBrandIdentity.abaPower:
        return 'ABA';
      default:
        return 'PWR';
    }
  }

  Widget _buildGenericBadge(Color accent) {
    final darker = Color.lerp(accent, const Color(0xFF040E0A), 0.42) ?? accent;
    final trimmed = name.trim();
    final showCategoryIcon = category != null &&
        (trimmed.isEmpty ||
            trimmed.toLowerCase().contains('recharge') ||
            trimmed.toLowerCase().contains('bill') ||
            trimmed.toLowerCase().contains('power meter'));

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [accent, darker],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: showCategoryIcon
            ? Icon(
                _fallbackCategoryIcon(category!),
                color: Colors.white,
                size: size * 0.48,
              )
            : Padding(
                padding: EdgeInsets.all(size * 0.18),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _monogram(trimmed),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: size * 0.36,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  IconData _fallbackCategoryIcon(VtuCategory cat) {
    switch (cat) {
      case VtuCategory.airtime:
        return Iconsax.call;
      case VtuCategory.data:
        return Iconsax.wifi;
      case VtuCategory.electricity:
        return Iconsax.flash_1;
      case VtuCategory.cableTv:
        return Icons.live_tv_rounded;
    }
  }

  String _monogram(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^A-Za-z0-9\s]'), '').trim();
    if (cleaned.isEmpty) return 'TR';
    final parts = cleaned.split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return cleaned.substring(0, cleaned.length >= 2 ? 2 : 1).toUpperCase();
  }
}

class _MtnOvalPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: size.width * 0.78,
      height: size.height * 0.44,
    );
    final paint = Paint()
      ..color = const Color(0xFF101820)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.width * 0.055).clamp(1.2, 3.0);
    canvas.drawOval(rect, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _AirtelWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (size.width * 0.085).clamp(1.6, 4.2);

    final path = Path()
      ..moveTo(size.width * 0.34, size.height * 0.45)
      ..cubicTo(
        size.width * 0.25,
        size.height * 0.16,
        size.width * 0.74,
        size.height * 0.14,
        size.width * 0.66,
        size.height * 0.42,
      )
      ..cubicTo(
        size.width * 0.6,
        size.height * 0.56,
        size.width * 0.41,
        size.height * 0.47,
        size.width * 0.49,
        size.height * 0.34,
      );
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GloHighlightPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final arcPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.26)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (size.width * 0.06).clamp(1.2, 2.8);

    final rect = Rect.fromCircle(
      center: Offset(size.width * 0.5, size.height * 0.5),
      radius: size.width * 0.36,
    );
    canvas.drawArc(rect, -2.5, 1.35, false, arcPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DstvArcPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (size.width * 0.06).clamp(1.2, 2.6);
    final rect = Rect.fromCircle(
      center: Offset(size.width * 0.5, size.height * 0.5),
      radius: size.width * 0.36,
    );
    canvas.drawArc(rect, -1.1, 1.1, false, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _StarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final cy = size.height * 0.34;
    final outer = size.width * 0.16;
    final inner = outer * 0.44;
    final path = Path();
    for (int i = 0; i < 10; i++) {
      final r = i.isEven ? outer : inner;
      final angle = -1.5707963 + (i * 3.14159265 / 5);
      final x = cx + r * (i == 0 ? 0 : _cosApprox(angle));
      final y = cy + r * (i == 0 ? -1 : _sinApprox(angle));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  double _cosApprox(double radians) {
    // 5-term Taylor reduction after wrapping to [-pi, pi]
    var x = radians;
    const twoPi = 6.28318530718;
    const pi = 3.14159265359;
    while (x > pi) {
      x -= twoPi;
    }
    while (x < -pi) {
      x += twoPi;
    }
    final x2 = x * x;
    return 1 - x2 / 2 + (x2 * x2) / 24 - (x2 * x2 * x2) / 720;
  }

  double _sinApprox(double radians) => _cosApprox(radians - 1.57079632679);

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ShowmaxArcPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stroke = (size.width * 0.065).clamp(1.3, 3.0);
    final rect = Rect.fromCircle(
      center: Offset(size.width * 0.5, size.height * 0.5),
      radius: size.width * 0.38,
    );
    canvas.drawArc(
      rect,
      -2.7,
      1.6,
      false,
      Paint()
        ..color = const Color(0xFFE6007E)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
    canvas.drawArc(
      rect,
      0.45,
      1.6,
      false,
      Paint()
        ..color = const Color(0xFF00C8FF)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LightningBoltPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final top = size.height * 0.16;
    final mid = size.height * 0.34;
    final bottom = size.height * 0.5;
    final w = size.width * 0.11;

    final path = Path()
      ..moveTo(cx + w * 0.3, top)
      ..lineTo(cx - w, mid + size.height * 0.02)
      ..lineTo(cx + w * 0.05, mid + size.height * 0.02)
      ..lineTo(cx - w * 0.25, bottom)
      ..lineTo(cx + w, mid - size.height * 0.02)
      ..lineTo(cx - w * 0.05, mid - size.height * 0.02)
      ..close();

    canvas.drawPath(
      path,
      Paint()..color = Colors.white.withValues(alpha: 0.92),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
