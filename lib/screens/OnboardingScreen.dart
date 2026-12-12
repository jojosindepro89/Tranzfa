import 'dart:async';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import '../theme/AppTheme.dart';
import '../widgets/TranzfaUi.dart';
import 'LoginScreen.dart';
import 'SignupFlowScreen.dart';
import 'SupportCenterScreen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  Timer? _autoSlideTimer;
  int _currentPage = 0;

  static const List<_OnboardingSlide> _slides = [
    _OnboardingSlide(
      imageAsset: 'assets/splash/OnboardMobileBanking.jpg',
      title: 'Bank freely.\nRight from your phone.',
      subtitle:
          'Open a Naira Savings NUBAN in minutes, manage Verve, Mastercard & Visa cards, and send money instantly.',
      alignment: Alignment(0, -0.25),
    ),
    _OnboardingSlide(
      imageAsset: 'assets/splash/OnboardInternational.jpg',
      title: 'International\ntransactions made easy.',
      subtitle:
          'Hold USD, EUR & GBP global accounts, receive cross-border wires, and convert currencies smoothly worldwide.',
      alignment: Alignment.center,
    ),
    _OnboardingSlide(
      imageAsset: 'assets/splash/OnboardVaultSafe.jpg',
      title: 'Your money stays\nlocked & safe.',
      subtitle:
          'Protected with a biometric Safe vault, PIN security, instant card freeze controls, and NDIC & CBN oversight.',
      alignment: Alignment.center,
    ),
    _OnboardingSlide(
      imageAsset: 'assets/splash/OnboardAiChat.jpg',
      title: 'Smart AI banking\ndiscussions 24/7.',
      subtitle:
          'Chat or speak with Tranzfa AI anytime to track spending, draft free client invoices, and resolve queries fast.',
      alignment: Alignment(0, -0.2),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _startAutoSlide();
  }

  void _startAutoSlide() {
    _autoSlideTimer?.cancel();
    _autoSlideTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || !_pageController.hasClients) return;
      final next = (_currentPage + 1) % _slides.length;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _openAuth({required bool isLogin}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => isLogin ? const LoginScreen() : const SignupFlowScreen(),
      ),
    );
  }

  void _selectSlide(int index) {
    final safeIdx = index.clamp(0, _slides.length - 1);
    setState(() => _currentPage = safeIdx);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        safeIdx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
    _startAutoSlide();
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_currentPage];

    return Scaffold(
      backgroundColor: const Color(0xFF020B20),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Full-Page Edge-to-Edge Auto-Sliding Stock Photography
          Positioned.fill(
            child: PageView.builder(
              controller: _pageController,
              itemCount: _slides.length,
              onPageChanged: (index) {
                setState(() => _currentPage = index);
                _startAutoSlide();
              },
              itemBuilder: (context, index) {
                final item = _slides[index];
                return Image.asset(
                  item.imageAsset,
                  key: Key('onboardingSlideImage_$index'),
                  fit: BoxFit.cover,
                  alignment: item.alignment,
                  errorBuilder: (_, __, ___) => Container(
                    decoration: const BoxDecoration(
                      gradient: AppTheme.brandPanelGradient,
                    ),
                  ),
                );
              },
            ),
          ),

          // Full-Page Contrast & Mood Scrim so White Text & Sapphire CTAs Pop Cleanly
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF010817).withValues(alpha: 0.62),
                      const Color(0xFF020B20).withValues(alpha: 0.14),
                      const Color(0xFF020B20).withValues(alpha: 0.54),
                      const Color(0xFF010714).withValues(alpha: 0.92),
                      const Color(0xFF00040B).withValues(alpha: 0.97),
                    ],
                    stops: const [0.0, 0.28, 0.56, 0.80, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // Foreground Brand Header + Slide Details & Actions Pinned Cleanly
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 20),
              child: Column(
                children: [
                  Row(
                    children: [
                      const TranzfaMark(size: 38),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'tranzfa',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 22,
                                height: 1.05,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: -0.45,
                              ),
                            ),
                            Text(
                              'DIGITAL BANKING',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.8),
                                letterSpacing: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const SupportCenterScreen(),
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.42),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.24),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Iconsax.headphone,
                                size: 14,
                                color: Colors.white,
                              ),
                              SizedBox(width: 5),
                              Text(
                                '24/7 Help',
                                style: TextStyle(
                                  fontFamily: 'Inter',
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
                  const Spacer(),
                  Flexible(
                    flex: 0,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 280),
                            child: SizedBox(
                              key: ValueKey('onboard_copy_$_currentPage'),
                              width: double.infinity,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    slide.title,
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 31,
                                      height: 1.14,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                      letterSpacing: -0.7,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    slide.subtitle,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 14,
                                      height: 1.48,
                                      color: Colors.white.withValues(
                                        alpha: 0.84,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),

                          // Subtle Automatic Slide Progress Indicators
                          Row(
                            children: List.generate(_slides.length, (i) {
                              final active = i == _currentPage;
                              return Expanded(
                                child: GestureDetector(
                                  onTap: () => _selectSlide(i),
                                  behavior: HitTestBehavior.opaque,
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      right: i == _slides.length - 1 ? 0 : 8,
                                      top: 4,
                                      bottom: 6,
                                    ),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 240),
                                      height: 4,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(3),
                                        gradient: active
                                            ? AppTheme.brandButtonGradient
                                            : null,
                                        color: active
                                            ? null
                                            : Colors.white.withValues(
                                                alpha: 0.24,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 16),

                          TranzfaPrimaryButton(
                            label: 'Get started',
                            height: 54,
                            onPressed: () => _openAuth(isLogin: false),
                          ),
                          const SizedBox(height: 11),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: OutlinedButton(
                              onPressed: () => _openAuth(isLogin: true),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white.withValues(
                                  alpha: 0.1,
                                ),
                                foregroundColor: Colors.white,
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.34),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: const Text(
                                'I already have an account',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Center(
                            child: GestureDetector(
                              onTap: () => _openAuth(isLogin: true),
                              child: RichText(
                                textAlign: TextAlign.center,
                                text: TextSpan(
                                  text: 'Already a member?  ',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 13,
                                    color: Colors.white.withValues(alpha: 0.72),
                                  ),
                                  children: const [
                                    TextSpan(
                                      text: 'Sign in',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF7EC2FF),
                                      ),
                                    ),
                                  ],
                                ),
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
        ],
      ),
    );
  }
}

class _OnboardingSlide {
  final String imageAsset;
  final String title;
  final String subtitle;
  final Alignment alignment;

  const _OnboardingSlide({
    required this.imageAsset,
    required this.title,
    required this.subtitle,
    required this.alignment,
  });
}
