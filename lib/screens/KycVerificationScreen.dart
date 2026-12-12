import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../models/BankingModels.dart';
import '../services/BankingService.dart';
import '../widgets/TranzfaUi.dart';

class KycVerificationScreen extends StatefulWidget {
  final KycTierLevel targetTier;

  const KycVerificationScreen({
    super.key,
    required this.targetTier,
  });

  @override
  State<KycVerificationScreen> createState() => _KycVerificationScreenState();
}

class _KycVerificationScreenState extends State<KycVerificationScreen> with SingleTickerProviderStateMixin {
  int _currentStep = 1; // 1: ID Info, 2: Document Scan, 3: Biometric Scan, 4: Success

  // Form Fields
  String _selectedDocType = 'NIN';
  final _idNumberController = TextEditingController();
  final _addressController = TextEditingController();
  
  bool _frontPhotoCaptured = false;
  bool _backPhotoCaptured = false;

  // Biometric Scan Animation State
  late AnimationController _scannerAnimController;
  String _biometricStatus = 'Live identity verification is not configured';
  double _scanProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _scannerAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _scannerAnimController.dispose();
    _idNumberController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _startBiometricScan() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Identity verification is not connected to an approved provider yet. Your KYC tier was not changed.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final cardBg = t.card;
    final textColor = t.textPrimary;
    final sub = t.textMuted;
    final border = t.border;
    final green = t.jade;

    final bankService = Provider.of<BankingService>(context);
    final targetInfo = bankService.getKycTierInfo(widget.targetTier);

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              TranzfaBackHeader(
                title: 'Identity verification',
                onBack: () {
                  if (_currentStep > 1 && _currentStep < 4) {
                    setState(() => _currentStep--);
                  } else {
                    Navigator.of(context).pop();
                  }
                },
              ),
              if (_currentStep < 4)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${targetInfo.badgeText} • Step $_currentStep of 3',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: sub,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TranzfaProgressBar(value: (_currentStep / 3.0).clamp(0.0, 1.0)),
                    ],
                  ),
                ),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: _buildCurrentStepWidget(
                      cardBg,
                      textColor,
                      sub,
                      border,
                      green,
                      targetInfo,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentStepWidget(
    Color cardBg,
    Color textColor,
    Color sub,
    Color border,
    Color green,
    KycTierInfo targetInfo,
  ) {
    switch (_currentStep) {
      case 1:
        return _buildStep1Info(cardBg, textColor, sub, border, green, targetInfo);
      case 2:
        return _buildStep2DocumentScan(cardBg, textColor, sub, border, green);
      case 3:
        return _buildStep3BiometricScan(cardBg, textColor, sub, border, green);
      case 4:
      default:
        return _buildStep4Success(cardBg, textColor, sub, green, targetInfo);
    }
  }

  // STEP 1: ID & ADDRESS DETAILS
  Widget _buildStep1Info(
    Color cardBg,
    Color textColor,
    Color sub,
    Color border,
    Color green,
    KycTierInfo targetInfo,
  ) {
    return Column(
      key: const ValueKey(1),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Provide Identification',
          style: TextStyle(color: textColor, fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          'Select your valid government issued document type to verify your identity for ${targetInfo.title}.',
          style: TextStyle(color: sub, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 24),

        // DOCUMENT TYPE CHIPS
        Text('DOCUMENT TYPE', style: TextStyle(color: sub, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: ['NIN', 'Passport', 'Driver License', 'Voter Card'].map((doc) {
            final selected = _selectedDocType == doc;
            return ChoiceChip(
              label: Text(doc),
              selected: selected,
              onSelected: (val) {
                if (val) setState(() => _selectedDocType = doc);
              },
              selectedColor: green,
              backgroundColor: cardBg,
              labelStyle: TextStyle(
                color: selected ? Colors.black : textColor,
                fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                fontSize: 13,
              ),
              side: BorderSide(color: selected ? green : border),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            );
          }).toList(),
        ),

        const SizedBox(height: 24),

        // ID NUMBER FIELD
        Text('DOCUMENT / ID NUMBER', style: TextStyle(color: sub, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        const SizedBox(height: 8),
        TextField(
          controller: _idNumberController,
          style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            filled: true,
            fillColor: cardBg,
            hintText: 'Enter your $_selectedDocType number',
            hintStyle: TextStyle(color: sub.withOpacity(0.6), fontSize: 14),
            prefixIcon: Icon(Iconsax.card, color: green, size: 20),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: border)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: border)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: green, width: 1.5)),
          ),
        ),

        const SizedBox(height: 20),

        // RESIDENTIAL ADDRESS FIELD
        Text('RESIDENTIAL ADDRESS', style: TextStyle(color: sub, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        const SizedBox(height: 8),
        TextField(
          controller: _addressController,
          maxLines: 2,
          style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            filled: true,
            fillColor: cardBg,
            hintText: 'Enter full home address',
            hintStyle: TextStyle(color: sub.withOpacity(0.6), fontSize: 14),
            prefixIcon: Icon(Iconsax.location, color: green, size: 20),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: border)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: border)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: green, width: 1.5)),
          ),
        ),

        const SizedBox(height: 36),

        TranzfaPrimaryButton(
          label: 'Continue to Document Upload',
          onPressed: () => setState(() => _currentStep = 2),
        ),
      ],
    );
  }

  // STEP 2: DOCUMENT CAMERA CAPTURE SIMULATION
  Widget _buildStep2DocumentScan(
    Color cardBg,
    Color textColor,
    Color sub,
    Color border,
    Color green,
  ) {
    return Column(
      key: const ValueKey(2),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Document Photo Capture',
          style: TextStyle(color: textColor, fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          'Position your official $_selectedDocType inside the frame. Ensure clear lighting without glare.',
          style: TextStyle(color: sub, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 24),

        // MOCK CAMERA VIEW CONTAINER
        Container(
          height: 220,
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFF03100B),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: border, width: 1.5),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // CORNER OVERLAYS
              Positioned(
                top: 20, left: 20,
                child: Container(width: 24, height: 24, decoration: BoxDecoration(border: Border(top: BorderSide(color: green, width: 3), left: BorderSide(color: green, width: 3)))),
              ),
              Positioned(
                top: 20, right: 20,
                child: Container(width: 24, height: 24, decoration: BoxDecoration(border: Border(top: BorderSide(color: green, width: 3), right: BorderSide(color: green, width: 3)))),
              ),
              Positioned(
                bottom: 20, left: 20,
                child: Container(width: 24, height: 24, decoration: BoxDecoration(border: Border(bottom: BorderSide(color: green, width: 3), left: BorderSide(color: green, width: 3)))),
              ),
              Positioned(
                bottom: 20, right: 20,
                child: Container(width: 24, height: 24, decoration: BoxDecoration(border: Border(bottom: BorderSide(color: green, width: 3), right: BorderSide(color: green, width: 3)))),
              ),


              // CAMERA SCAN ICON & MOCK CARD
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _frontPhotoCaptured ? Icons.check_circle_rounded : Iconsax.camera,
                    color: _frontPhotoCaptured ? green : sub,
                    size: 48,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _frontPhotoCaptured ? '$_selectedDocType Front Photo Captured ✓' : 'Align $_selectedDocType within frame',
                    style: TextStyle(
                      color: _frontPhotoCaptured ? green : sub,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _frontPhotoCaptured = !_frontPhotoCaptured),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: _frontPhotoCaptured ? green : border, width: 1.5),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: Icon(_frontPhotoCaptured ? Icons.check_rounded : Iconsax.camera, color: _frontPhotoCaptured ? green : textColor, size: 18),
                label: Text(_frontPhotoCaptured ? 'Front Done' : 'Capture Front', style: TextStyle(color: _frontPhotoCaptured ? green : textColor, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _backPhotoCaptured = !_backPhotoCaptured),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: _backPhotoCaptured ? green : border, width: 1.5),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: Icon(_backPhotoCaptured ? Icons.check_rounded : Iconsax.camera, color: _backPhotoCaptured ? green : textColor, size: 18),
                label: Text(_backPhotoCaptured ? 'Back Done' : 'Capture Back', style: TextStyle(color: _backPhotoCaptured ? green : textColor, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),

        const SizedBox(height: 36),

        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: (_frontPhotoCaptured || _backPhotoCaptured)
                ? () {
                    setState(() => _currentStep = 3);
                    _startBiometricScan();
                  }
                : () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Please capture at least the front of your document to proceed.')),
                    );
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: green,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(27)),
              elevation: 0,
            ),
            child: const Text('Proceed to Biometric Liveness Check', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          ),
        ),
      ],
    );
  }

  // STEP 3: ANIMATED BIOMETRIC LIVENESS SCANNER
  Widget _buildStep3BiometricScan(
    Color cardBg,
    Color textColor,
    Color sub,
    Color border,
    Color green,
  ) {
    return Column(
      key: const ValueKey(3),
      children: [
        const SizedBox(height: 10),
        Text(
          'Biometric Liveness Scan',
          style: TextStyle(color: textColor, fontSize: 22, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Text(
          'Hold your phone at eye level. Our biometric check will confirm your liveness in real time.',
          style: TextStyle(color: sub, fontSize: 13, height: 1.4),
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 36),

        // OVAL SCANNER CONTAINER WITH ROTATING RADAR EFFECT
        Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              // OUTER PULSE RING
              AnimatedBuilder(
                animation: _scannerAnimController,
                builder: (context, child) {
                  return Container(
                    width: 220 + (_scannerAnimController.value * 20),
                    height: 270 + (_scannerAnimController.value * 20),
                    decoration: BoxDecoration(
                      shape: BoxShape.rectangle,
                      borderRadius: BorderRadius.circular(140),
                      border: Border.all(
                        color: green.withOpacity(0.3 - (_scannerAnimController.value * 0.2)),
                        width: 3,
                      ),
                    ),
                  );
                },
              ),

              // MAIN OVAL SCANNER FRAME
              Container(
                width: 210,
                height: 260,
                decoration: BoxDecoration(
                  color: const Color(0xFF04140D),
                  borderRadius: BorderRadius.circular(130),
                  border: Border.all(color: green, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: green.withOpacity(0.25),
                      blurRadius: 25,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(130),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // USER FACE AVATAR SILHOUETTE
                      Icon(Icons.person_rounded, size: 160, color: sub.withOpacity(0.4)),

                      // SCANNING LASER BAR
                      AnimatedBuilder(
                        animation: _scannerAnimController,
                        builder: (context, child) {
                          return Positioned(
                            top: 20 + (_scannerAnimController.value * 200),
                            left: 0,
                            right: 0,
                            child: Container(
                              height: 3,
                              decoration: BoxDecoration(
                                color: green,
                                boxShadow: [
                                  BoxShadow(
                                    color: green,
                                    blurRadius: 10,
                                    spreadRadius: 3,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 32),

        // PROGRESS BAR
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            children: [
              LinearProgressIndicator(
                value: _scanProgress,
                backgroundColor: border,
                color: green,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 14),
              Text(
                _biometricStatus,
                style: TextStyle(color: green, fontWeight: FontWeight.bold, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),

        const SizedBox(height: 30),

        OutlinedButton.icon(
          onPressed: _startBiometricScan,
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: border),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
          icon: Icon(Icons.refresh_rounded, color: sub, size: 18),
          label: Text('Verification unavailable', style: TextStyle(color: sub, fontSize: 13)),
        ),
      ],
    );
  }

  // STEP 4: VERIFICATION SUCCESS & TIER UNLOCKED
  Widget _buildStep4Success(
    Color cardBg,
    Color textColor,
    Color sub,
    Color green,
    KycTierInfo targetInfo,
  ) {
    return Column(
      key: const ValueKey(4),
      children: [
        const SizedBox(height: 20),

        // CELEBRATION ICON BADGE
        Container(
          width: 90,
          height: 90,
          decoration: BoxDecoration(
            color: green.withOpacity(0.15),
            shape: BoxShape.circle,
            border: Border.all(color: green, width: 2),
          ),
          child: Icon(Icons.verified_user_rounded, color: green, size: 48),
        ),


        const SizedBox(height: 24),

        Text(
          'Verification Approved!',
          style: TextStyle(color: textColor, fontSize: 24, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 8),

        Text(
          'Your documents and biometric identity have been successfully verified.',
          style: TextStyle(color: sub, fontSize: 14, height: 1.4),
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 28),

        // UNLOCKED TIER SUMMARY CARD
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: green.withOpacity(0.4), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: green.withOpacity(0.1),
                blurRadius: 20,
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
                  Text(
                    targetInfo.title,
                    style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 17),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: green,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'ACTIVE NOW',
                      style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 10),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 14),
              _perkRow('Daily Limit:', targetInfo.dailyLimit > 0 ? '₦${targetInfo.dailyLimit.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}' : 'Unlimited', textColor, green),
              const SizedBox(height: 8),
              _perkRow('Single Transfer:', '₦${targetInfo.singleLimit.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')}', textColor, green),
              const SizedBox(height: 8),
              _perkRow('Status:', 'Full Identity Verification Complete', textColor, green),
            ],
          ),
        ),

        const SizedBox(height: 36),

        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop(); // Back to KYC Overview
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: green,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(27)),
              elevation: 0,
            ),
            child: const Text('Return to KYC Dashboard', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
        ),
      ],
    );
  }

  Widget _perkRow(String label, String value, Color textColor, Color green) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFF7A9489), fontSize: 13, fontWeight: FontWeight.w500)),
        Text(value, style: TextStyle(color: textColor, fontSize: 13, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
