import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../services/ApiService.dart';
import '../services/BankingService.dart';
import '../theme/AppTheme.dart';
import '../widgets/TranzfaUi.dart';
import 'SupportCenterScreen.dart';

class PersonalDetailsScreen extends StatefulWidget {
  const PersonalDetailsScreen({super.key});

  @override
  State<PersonalDetailsScreen> createState() => _PersonalDetailsScreenState();
}

class _PersonalDetailsScreenState extends State<PersonalDetailsScreen> {
  late TextEditingController _fullNameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _addressController;
  late TextEditingController _nokNameController;
  late TextEditingController _nokRelController;
  late TextEditingController _nokPhoneController;

  final ImagePicker _imagePicker = ImagePicker();
  bool _showBvn = false;
  bool _showNin = false;
  bool _isSaving = false;

  Future<void> _pickProfileImage(ImageSource source) async {
    final bank = Provider.of<BankingService>(context, listen: false);
    bank.setSuppressLifecycleLock(true);
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 720,
        maxHeight: 720,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      bank.updateUserAvatarBytes(bytes);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile picture updated!')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not access camera or gallery on this device.'),
        ),
      );
    } finally {
      bank.setSuppressLifecycleLock(false);
    }
  }

  void _showPhotoPickerSheet() {
    final t = TranzfaTokens.of(context);
    final bank = Provider.of<BankingService>(context, listen: false);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Profile Picture',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: t.iconBadgeDecoration(radius: 12),
                  alignment: Alignment.center,
                  child: Icon(Iconsax.gallery, size: 18, color: t.iconColor),
                ),
                title: Text(
                  'Choose from Gallery',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _pickProfileImage(ImageSource.gallery);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: t.iconBadgeDecoration(radius: 12),
                  alignment: Alignment.center,
                  child: Icon(Iconsax.camera, size: 18, color: t.iconColor),
                ),
                title: Text(
                  'Take a Photo',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _pickProfileImage(ImageSource.camera);
                },
              ),
              if (bank.userAvatarBytes != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: t.iconBadgeDecoration(radius: 12),
                    alignment: Alignment.center,
                    child: Icon(Iconsax.trash, size: 18, color: t.crimson),
                  ),
                  title: Text(
                    'Remove Profile Picture',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.crimson,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    bank.updateUserAvatarBytes(null);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    final service = Provider.of<BankingService>(context, listen: false);
    _fullNameController = TextEditingController(text: service.userFullName);
    _emailController = TextEditingController(text: service.userEmail);
    _phoneController = TextEditingController(text: service.userPhone);
    _addressController = TextEditingController(text: service.userAddress);
    _nokNameController = TextEditingController(text: service.nextOfKinName);
    _nokRelController = TextEditingController(text: service.nextOfKinRelationship);
    _nokPhoneController = TextEditingController(text: service.nextOfKinPhone);
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _nokNameController.dispose();
    _nokRelController.dispose();
    _nokPhoneController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    setState(() => _isSaving = true);
    final bankService = Provider.of<BankingService>(context, listen: false);
    final fullName = _fullNameController.text.trim();
    final parts = fullName.split(RegExp(r'\s+'));
    final firstName = parts.isNotEmpty ? parts.first : '';
    final lastName = parts.length > 1 ? parts.skip(1).join(' ') : firstName;

    if (!bankService.isDemoSession &&
        ApiService.hasAuthBackend &&
        ApiService.jwtToken != null &&
        fullName.isNotEmpty) {
      final apiRes = await ApiService.updateProfile(
        firstName: firstName,
        lastName: lastName,
      );
      if (!mounted) return;
      if (apiRes['success'] != true) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              apiRes['message']?.toString() ?? 'Could not save details on server.',
            ),
          ),
        );
        return;
      }
      if (apiRes['profile'] is Map<String, dynamic>) {
        bankService.applyServerProfile(apiRes['profile'] as Map<String, dynamic>);
      }
    }

    if (!mounted) return;
    bankService.updatePersonalDetails(
      fullName: fullName,
      email: _emailController.text.trim(),
      phone: _phoneController.text.trim(),
      address: _addressController.text.trim(),
      nextOfKinName: _nokNameController.text.trim(),
      nextOfKinRelationship: _nokRelController.text.trim(),
      nextOfKinPhone: _nokPhoneController.text.trim(),
    );

    setState(() => _isSaving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Color(0xFF00C88C)),
            SizedBox(width: 10),
            Text('Personal Details successfully updated!'),
          ],
        ),
        backgroundColor: const Color(0xFF0D281E),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final bg = t.bg;
    final cardBg = t.card;
    final textColor = t.textPrimary;
    final sub = t.textMuted;
    final border = t.border;
    final green = t.jade;

    return Scaffold(
      backgroundColor: bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              TranzfaBackHeader(
                title: 'Personal details',
                onCall: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const SupportCenterScreen(),
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your personal information',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: textColor,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.44,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Keep your details accurate and up to date.',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: sub,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // USER PROFILE GRADIENT BANNER WITH PHOTO UPLOAD
                      TranzfaGradientCard(
                        padding: const EdgeInsets.all(18),
                        child: Row(
                          children: [
                            TranzfaProfileAvatar(
                              key: const Key('personalDetailsAvatar'),
                              size: 58,
                              avatarBytes: bankService.userAvatarBytes,
                              showCameraBadge: true,
                              borderRadius: 18,
                              onTap: _showPhotoPickerSheet,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    bankService.userFullName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      color: Colors.white,
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    bankService.userTag,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color:
                                          Colors.white.withValues(alpha: 0.8),
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  GestureDetector(
                                    onTap: _showPhotoPickerSheet,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        gradient: AppTheme.brandButtonGradient,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.25),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Iconsax.camera,
                                            size: 13,
                                            color: Colors.white,
                                          ),
                                          const SizedBox(width: 5),
                                          Flexible(
                                            child: Text(
                                              bankService.userAvatarBytes !=
                                                      null
                                                  ? 'Change Picture'
                                                  : 'Add Profile Picture',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontFamily: 'Inter',
                                                color: Colors.white,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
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
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

              // ── SECTION 1: BASIC INFORMATION ──
              _sectionTitle('BASIC INFORMATION', sub),
              const SizedBox(height: 12),
              _formCard(cardBg, border, [
                _inputField('FULL LEGAL NAME', _fullNameController, Iconsax.user, textColor, sub, border, green),
                const SizedBox(height: 16),
                _inputField('EMAIL ADDRESS', _emailController, Iconsax.sms, textColor, sub, border, green, isVerified: true),
                const SizedBox(height: 16),
                _inputField('PHONE NUMBER', _phoneController, Iconsax.call, textColor, sub, border, green, isVerified: true),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _readOnlyField('DATE OF BIRTH', bankService.userDob, Iconsax.calendar_1, textColor, sub, border)),
                    const SizedBox(width: 12),
                    Expanded(child: _readOnlyField('GENDER', bankService.userGender, Iconsax.user_search, textColor, sub, border)),
                  ],
                ),
              ]),

              const SizedBox(height: 24),

              // ── SECTION 2: RESIDENTIAL ADDRESS ──
              _sectionTitle('RESIDENTIAL ADDRESS', sub),
              const SizedBox(height: 12),
              _formCard(cardBg, border, [
                _inputField('HOME ADDRESS', _addressController, Iconsax.location, textColor, sub, border, green, maxLines: 2),
                const SizedBox(height: 16),
                _readOnlyField('NATIONALITY / COUNTRY', 'Nigeria 🇳🇬', Iconsax.global, textColor, sub, border),
              ]),

              const SizedBox(height: 24),

              // ── SECTION 3: LEGAL IDENTIFICATION (GOVERNMENT VERIFIED) ──
              _sectionTitle('GOVERNMENT IDENTIFICATION', sub),
              const SizedBox(height: 12),
              _formCard(cardBg, border, [
                _sensitiveIdTile(
                  title: 'Bank Verification Number (BVN)',
                  value: bankService.userBvn,
                  isVisible: _showBvn,
                  onToggle: () => setState(() => _showBvn = !_showBvn),
                  textColor: textColor,
                  sub: sub,
                  border: border,
                  green: green,
                ),
                const SizedBox(height: 14),
                _sensitiveIdTile(
                  title: 'National Identification Number (NIN)',
                  value: bankService.userNin,
                  isVisible: _showNin,
                  onToggle: () => setState(() => _showNin = !_showNin),
                  textColor: textColor,
                  sub: sub,
                  border: border,
                  green: green,
                ),
              ]),

              const SizedBox(height: 24),

              // ── SECTION 4: NEXT OF KIN ──
              _sectionTitle('NEXT OF KIN INFORMATION', sub),
              const SizedBox(height: 12),
              _formCard(cardBg, border, [
                _inputField('NEXT OF KIN NAME', _nokNameController, Iconsax.user_tag, textColor, sub, border, green),
                const SizedBox(height: 16),
                _inputField('RELATIONSHIP', _nokRelController, Iconsax.heart, textColor, sub, border, green),
                const SizedBox(height: 16),
                _inputField('NEXT OF KIN PHONE', _nokPhoneController, Iconsax.call, textColor, sub, border, green),
              ]),

              const SizedBox(height: 32),

              // ── SAVE BUTTON ──
              TranzfaPrimaryButton(
                label: 'Save changes',
                isLoading: _isSaving,
                onPressed: _isSaving ? null : _saveProfile,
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

  Widget _sectionTitle(String title, Color sub) {
    return Text(
      title,
      style: TextStyle(
        fontFamily: 'Inter',
        color: sub,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.0,
      ),
    );
  }

  Widget _formCard(Color cardBg, Color border, List<Widget> children) {
    return TranzfaSurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _inputField(
    String label,
    TextEditingController controller,
    IconData icon,
    Color textColor,
    Color sub,
    Color border,
    Color green, {
    bool isVerified = false,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(color: sub, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.8),
              ),
            ),
            if (isVerified) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: green.withOpacity(0.15), borderRadius: BorderRadius.circular(8)),
                child: const Text('VERIFIED', style: TextStyle(color: Color(0xFF00C88C), fontSize: 9, fontWeight: FontWeight.bold)),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          maxLines: maxLines,
          style: TextStyle(color: textColor, fontWeight: FontWeight.w600, fontSize: 14),
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            prefixIcon: Icon(icon, color: green, size: 18),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: border)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: border)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: green, width: 1.5)),
          ),
        ),
      ],
    );
  }

  Widget _readOnlyField(String label, String value, IconData icon, Color textColor, Color sub, Color border) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: sub, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.8)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: border.withOpacity(0.3),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Icon(icon, color: sub, size: 18),
              const SizedBox(width: 10),
              Expanded(child: Text(value, style: TextStyle(color: textColor, fontWeight: FontWeight.w600, fontSize: 13))),
              Icon(Icons.lock_outline_rounded, color: sub, size: 14),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sensitiveIdTile({
    required String title,
    required String value,
    required bool isVisible,
    required VoidCallback onToggle,
    required Color textColor,
    required Color sub,
    required Color border,
    required Color green,
  }) {
    final trimmed = value.trim();
    final isMissing = trimmed.isEmpty;
    final String masked;
    if (isMissing) {
      masked = 'Not verified';
    } else if (trimmed.length <= 8) {
      masked = '•' * trimmed.length;
    } else {
      masked = '${trimmed.substring(0, 4)} •••• ${trimmed.substring(trimmed.length - 4)}';
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: border.withOpacity(0.2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Icon(Icons.shield_rounded, color: green, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: TextStyle(color: sub, fontSize: 11, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        isVisible ? (isMissing ? 'Not verified' : trimmed) : masked,
                        style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 1.0),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: isMissing ? null : onToggle,
            icon: Icon(isVisible ? Iconsax.eye : Iconsax.eye_slash, color: sub, size: 18),
          ),
        ],
      ),
    );
  }
}
