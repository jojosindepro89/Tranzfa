import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../models/BankingModels.dart';
import '../services/ApiService.dart';
import '../services/BankingService.dart';
import '../widgets/TranzfaKycDocumentPicker.dart';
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

class _KycVerificationScreenState extends State<KycVerificationScreen> {
  int _currentStep = 1; // 1: ID Info, 2: Document Upload, 3: Saved Confirmation

  // Form Fields
  String _selectedDocType = 'NIN';
  final _idNumberController = TextEditingController();
  final _bvnController = TextEditingController();
  final _addressController = TextEditingController();

  TranzfaPickedKycDoc? _frontDoc;
  TranzfaPickedKycDoc? _backDoc;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _idNumberController.dispose();
    _bvnController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  String get _backendDocType => switch (_selectedDocType) {
        'Passport' => 'PASSPORT',
        'Driver License' => 'DRIVERS_LICENSE',
        'Voter Card' => 'VOTERS_CARD',
        _ => 'NATIONAL_ID',
      };

  Future<void> _pickDocument({required bool isFront}) async {
    final doc = await TranzfaKycDocumentPicker.showPickerSheet(
      context,
      title: isFront
          ? 'Upload $_selectedDocType Front Copy'
          : 'Upload $_selectedDocType Back Copy',
    );
    if (doc == null || !mounted) return;
    setState(() {
      if (isFront) {
        _frontDoc = doc;
      } else {
        _backDoc = doc;
      }
    });
  }

  Future<void> _submitKycDocument() async {
    if (_isSubmitting) return;
    if (_frontDoc == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Upload the front image or PDF of your document first.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final res = await ApiService.uploadKycDocument(
      documentType: _backendDocType,
      documentNumber: _idNumberController.text.trim(),
      documentUrl: _frontDoc!.dataUri,
      documentBackUrl: _backDoc?.dataUri,
      bvnOrNin: _bvnController.text.trim().isEmpty
          ? null
          : _bvnController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (res['success'] == true) {
      final profile = res['profile'];
      if (profile is Map) {
        Provider.of<BankingService>(context, listen: false)
            .applyServerProfile(Map<String, dynamic>.from(profile));
      }
      setState(() => _currentStep = 3);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: TranzfaTokens.of(context).crimson,
          content: Text(
            res['message']?.toString() ?? 'Could not upload KYC document.',
          ),
        ),
      );
    }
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
                  if (_currentStep == 2) {
                    setState(() => _currentStep = 1);
                  } else {
                    Navigator.of(context).pop();
                  }
                },
              ),
              if (_currentStep < 3)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${targetInfo.badgeText} • Step $_currentStep of 2',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: sub,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TranzfaProgressBar(value: (_currentStep / 2.0).clamp(0.0, 1.0)),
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
      default:
        return _buildStep3Submitted(cardBg, textColor, sub, green, targetInfo);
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
          key: const Key('kycDocNumberField'),
          controller: _idNumberController,
          style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            filled: true,
            fillColor: cardBg,
            hintText: 'Enter your $_selectedDocType number',
            hintStyle: TextStyle(color: sub.withValues(alpha: 0.6), fontSize: 14),
            prefixIcon: Icon(Iconsax.card, color: green, size: 20),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: border)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: border)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: green, width: 1.5)),
          ),
        ),

        const SizedBox(height: 20),

        // BVN FIELD (Compulsory when not yet verified)
        Text('BVN (11 DIGITS)', style: TextStyle(color: sub, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
        const SizedBox(height: 8),
        TextField(
          key: const Key('kycBvnField'),
          controller: _bvnController,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(11),
          ],
          style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            filled: true,
            fillColor: cardBg,
            hintText: '11-digit BVN (if not yet submitted)',
            hintStyle: TextStyle(color: sub.withValues(alpha: 0.6), fontSize: 14),
            prefixIcon: Icon(Icons.verified_outlined, color: green, size: 20),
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
            hintStyle: TextStyle(color: sub.withValues(alpha: 0.6), fontSize: 14),
            prefixIcon: Icon(Iconsax.location, color: green, size: 20),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: border)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: border)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: green, width: 1.5)),
          ),
        ),

        const SizedBox(height: 36),

        TranzfaPrimaryButton(
          label: 'Continue to Document Upload',
          onPressed: () {
            if (_idNumberController.text.trim().length < 5) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Enter your valid $_selectedDocType number.'),
                ),
              );
              return;
            }
            final bvn = _bvnController.text.trim();
            if (bvn.isNotEmpty && !RegExp(r'^\d{11}$').hasMatch(bvn)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('BVN must be 11 digits.')),
              );
              return;
            }
            setState(() => _currentStep = 2);
          },
        ),
      ],
    );
  }

  // STEP 2: DOCUMENT UPLOAD
  Widget _buildStep2DocumentScan(
    Color cardBg,
    Color textColor,
    Color sub,
    Color border,
    Color green,
  ) {
    final frontReady = _frontDoc != null;
    final backReady = _backDoc != null;
    return Column(
      key: const ValueKey(2),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Upload ID Document',
          style: TextStyle(color: textColor, fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          'Upload clear photos or PDF copies of your $_selectedDocType. Tranzfa stores these securely until CBS verification goes live.',
          style: TextStyle(color: sub, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 24),

        Container(
          padding: const EdgeInsets.all(20),
          width: double.infinity,
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: frontReady ? green : border,
              width: frontReady ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                frontReady ? Icons.check_circle_rounded : Icons.upload_file_rounded,
                color: frontReady ? green : sub,
                size: 44,
              ),
              const SizedBox(height: 12),
              Text(
                frontReady
                    ? '$_selectedDocType Front Uploaded: ${_frontDoc!.name}'
                    : 'Tap below to capture or pick $_selectedDocType copy',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: frontReady ? green : textColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
              if (backReady) ...[
                const SizedBox(height: 6),
                Text(
                  'Back copy attached: ${_backDoc!.name}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: sub, fontSize: 12),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 20),

        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('kycUploadFrontBtn'),
                onPressed: () => _pickDocument(isFront: true),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: frontReady ? green : border, width: 1.5),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: Icon(frontReady ? Icons.check_rounded : Iconsax.camera, color: frontReady ? green : textColor, size: 18),
                label: Text(
                  frontReady ? 'Front Ready' : 'Upload Front *',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: frontReady ? green : textColor, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('kycUploadBackBtn'),
                onPressed: () => _pickDocument(isFront: false),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: backReady ? green : border, width: 1.5),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                icon: Icon(backReady ? Icons.check_rounded : Iconsax.document_upload, color: backReady ? green : textColor, size: 18),
                label: Text(
                  backReady ? 'Back Ready' : 'Upload Back',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: backReady ? green : textColor, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 32),

        TranzfaPrimaryButton(
          key: const Key('kycSubmitDocsBtn'),
          label: _isSubmitting ? 'Uploading Documents…' : 'Save & Submit for CBS Review',
          isLoading: _isSubmitting,
          onPressed: _isSubmitting ? null : _submitKycDocument,
        ),
      ],
    );
  }

  // STEP 3: DOCUMENTS SAVED FOR CBS REVIEW
  Widget _buildStep3Submitted(
    Color cardBg,
    Color textColor,
    Color sub,
    Color green,
    KycTierInfo targetInfo,
  ) {
    return Column(
      key: const ValueKey(3),
      children: [
        const SizedBox(height: 20),

        Container(
          width: 90,
          height: 90,
          decoration: BoxDecoration(
            color: green.withValues(alpha: 0.15),
            shape: BoxShape.circle,
            border: Border.all(color: green, width: 2),
          ),
          child: Icon(Icons.verified_user_rounded, color: green, size: 48),
        ),

        const SizedBox(height: 24),

        Text(
          'Documents Saved for CBS',
          style: TextStyle(color: textColor, fontSize: 24, fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 8),

        Text(
          'Your $_selectedDocType document is securely stored on your profile and queued for verification when Oreban CBS activates.',
          style: TextStyle(color: sub, fontSize: 14, height: 1.4),
          textAlign: TextAlign.center,
        ),

        const SizedBox(height: 28),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: green.withValues(alpha: 0.4), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      targetInfo.title,
                      style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 17),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: green,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'PENDING CBS',
                      style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 10),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 14),
              _perkRow('Document:', _selectedDocType, textColor, green),
              const SizedBox(height: 8),
              _perkRow('ID Number:', _idNumberController.text.trim(), textColor, green),
              const SizedBox(height: 8),
              _perkRow('Status:', 'Saved (Pending Review)', textColor, green),
            ],
          ),
        ),

        const SizedBox(height: 36),

        TranzfaPrimaryButton(
          label: 'Return to KYC Dashboard',
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
      ],
    );
  }

  Widget _perkRow(String label, String value, Color textColor, Color green) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: Color(0xFF7A9489), fontSize: 13, fontWeight: FontWeight.w500)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: textColor, fontSize: 13, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
