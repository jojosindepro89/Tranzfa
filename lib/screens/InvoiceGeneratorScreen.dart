import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../models/BankingModels.dart';
import '../services/AiService.dart';
import '../services/BankingService.dart';
import '../services/InvoicePdfService.dart';
import '../theme/AppTheme.dart';
import '../widgets/TranzfaUi.dart';
import 'TransactionReceiptScreen.dart';

class InvoiceGeneratorScreen extends StatefulWidget {
  const InvoiceGeneratorScreen({
    super.key,
    this.debugLogoPicker,
  });

  final Future<Uint8List?> Function()? debugLogoPicker;

  @override
  State<InvoiceGeneratorScreen> createState() => _InvoiceGeneratorScreenState();
}

class _InvoiceGeneratorScreenState extends State<InvoiceGeneratorScreen> {
  final TextEditingController _aiPromptController = TextEditingController();
  final TextEditingController _businessNameController = TextEditingController();
  final TextEditingController _customerNameController = TextEditingController();
  final TextEditingController _customerContactController =
      TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _itemDescController = TextEditingController();
  final TextEditingController _itemQtyController =
      TextEditingController(text: '1');
  final TextEditingController _itemPriceController = TextEditingController();

  final ImagePicker _imagePicker = ImagePicker();
  final List<InvoiceLineItem> _lineItems = [];
  String _dueDateOption = 'Due immediately';
  bool _isDraftingAi = false;
  bool _isBuildingPdf = false;
  bool _initializedIssuer = false;

  Uint8List? _logoBytes;
  String? _logoFileName;
  TranzfaInvoice? _activeInvoice;
  Uint8List? _activePdfBytes;
  String? _activePdfPath;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedIssuer) {
      _initializedIssuer = true;
      final bank = Provider.of<BankingService>(context, listen: false);
      if (bank.userFullName.trim().isNotEmpty) {
        _businessNameController.text = bank.userFullName.trim();
      }
    }
  }

  @override
  void dispose() {
    _aiPromptController.dispose();
    _businessNameController.dispose();
    _customerNameController.dispose();
    _customerContactController.dispose();
    _notesController.dispose();
    _itemDescController.dispose();
    _itemQtyController.dispose();
    _itemPriceController.dispose();
    super.dispose();
  }

  String _formatNaira(double amount) {
    final parts = amount.toStringAsFixed(2).split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '₦$intPart.${parts[1]}';
  }

  double get _totalAmount =>
      _lineItems.fold<double>(0.0, (sum, item) => sum + item.total);

  String _issuerName(BankingService bank) {
    final typed = _businessNameController.text.trim();
    if (typed.isNotEmpty) return typed;
    if (bank.userFullName.trim().isNotEmpty) return bank.userFullName.trim();
    return 'Tranzfa Merchant';
  }

  Future<void> _pickLogoFromGallery() async {
    final bank = Provider.of<BankingService>(context, listen: false);
    bank.setSuppressLifecycleLock(true);
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 960,
        maxHeight: 960,
        imageQuality: 90,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted || bytes.isEmpty) return;
      setState(() {
        _logoBytes = bytes;
        _logoFileName = picked.name;
      });
      await _rebuildActivePdfIfNeeded();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not access gallery on this device.'),
        ),
      );
    } finally {
      bank.setSuppressLifecycleLock(false);
    }
  }

  Future<void> _pickLogoFromFiles() async {
    final bank = Provider.of<BankingService>(context, listen: false);
    bank.setSuppressLifecycleLock(true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.image,
      );
      if (files.isEmpty || !mounted) return;
      final picked = files.first;
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty || !mounted) return;
      setState(() {
        _logoBytes = bytes;
        _logoFileName = picked.name;
      });
      await _rebuildActivePdfIfNeeded();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open file picker on this device.'),
        ),
      );
    } finally {
      bank.setSuppressLifecycleLock(false);
    }
  }

  Future<void> _openLogoPickerSheet() async {
    if (widget.debugLogoPicker != null) {
      final bytes = await widget.debugLogoPicker!();
      if (!mounted || bytes == null || bytes.isEmpty) return;
      setState(() {
        _logoBytes = bytes;
        _logoFileName = 'custom_logo.png';
      });
      await _rebuildActivePdfIfNeeded();
      return;
    }

    final t = TranzfaTokens.of(context);
    await showModalBottomSheet<void>(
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
                'Upload Business Logo (Optional)',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Your logo appears in the top banner of your generated PDF invoice.',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.textMuted,
                  fontSize: 12,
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
                  _pickLogoFromGallery();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: t.iconBadgeDecoration(radius: 12),
                  alignment: Alignment.center,
                  child: Icon(
                    Iconsax.document_upload,
                    size: 18,
                    color: t.iconColor,
                  ),
                ),
                title: Text(
                  'Pick PNG / JPG File',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _pickLogoFromFiles();
                },
              ),
              if (_logoBytes != null)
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
                    'Remove Logo',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.crimson,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    _removeLogo();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _removeLogo() async {
    setState(() {
      _logoBytes = null;
      _logoFileName = null;
    });
    await _rebuildActivePdfIfNeeded();
  }

  Future<void> _runAiDraft() async {
    final prompt = _aiPromptController.text.trim();
    if (prompt.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Describe what to bill (e.g. "UI Design for Tunde, 75000").'),
        ),
      );
      return;
    }

    final bank = Provider.of<BankingService>(context, listen: false);
    setState(() => _isDraftingAi = true);
    final res = await AiService.generateInvoiceDraft(
      prompt: prompt,
      businessName: _issuerName(bank),
    );
    if (!mounted) return;
    setState(() => _isDraftingAi = false);

    if (res['success'] == true && res['draft'] is Map<String, dynamic>) {
      final draft = res['draft'] as Map<String, dynamic>;
      final client = draft['customerName']?.toString().trim() ?? '';
      final contact = draft['customerContact']?.toString().trim() ?? '';
      final notes = draft['notes']?.toString().trim() ?? '';
      final dueDays = (draft['dueDays'] as num?)?.toInt() ?? 0;
      final rawItems = draft['items'];
      final parsedItems = <InvoiceLineItem>[];
      if (rawItems is List) {
        for (final entry in rawItems) {
          if (entry is Map) {
            final desc = entry['description']?.toString().trim() ?? 'Service';
            final qty = (entry['quantity'] as num?)?.toInt() ?? 1;
            final price = (entry['unitPrice'] as num?)?.toDouble() ?? 10000.0;
            parsedItems.add(
              InvoiceLineItem(
                description: desc,
                quantity: qty <= 0 ? 1 : qty,
                unitPrice: price <= 0 ? 10000.0 : price,
              ),
            );
          }
        }
      }
      setState(() {
        if (client.isNotEmpty) _customerNameController.text = client;
        if (contact.isNotEmpty) _customerContactController.text = contact;
        if (notes.isNotEmpty) _notesController.text = notes;
        if (dueDays <= 0) {
          _dueDateOption = 'Due immediately';
        } else if (dueDays <= 3) {
          _dueDateOption = 'Due in 3 days';
        } else {
          _dueDateOption = 'Due in 7 days';
        }
        if (parsedItems.isNotEmpty) {
          _lineItems
            ..clear()
            ..addAll(parsedItems);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['source'] == 'ai'
                ? 'Tranzfa AI drafted your Naira invoice cleanly.'
                : 'Smart invoice draft ready. Adjust any item below.',
          ),
        ),
      );
    }
  }

  void _addLineItem() {
    final desc = _itemDescController.text.trim();
    final qty = int.tryParse(_itemQtyController.text.trim()) ?? 1;
    final price = double.tryParse(
          _itemPriceController.text.replaceAll(',', '').trim(),
        ) ??
        0;
    if (desc.isEmpty || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter an item description and valid Naira price.'),
        ),
      );
      return;
    }
    setState(() {
      _lineItems.add(
        InvoiceLineItem(
          description: desc,
          quantity: qty <= 0 ? 1 : qty,
          unitPrice: price,
        ),
      );
      _itemDescController.clear();
      _itemPriceController.clear();
      _itemQtyController.text = '1';
    });
  }

  Future<void> _issueInvoice() async {
    final bank = Provider.of<BankingService>(context, listen: false);
    final customer = _customerNameController.text.trim();
    if (customer.isEmpty || _lineItems.isEmpty || _totalAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add a customer name and at least one billable item.'),
        ),
      );
      return;
    }

    final seq = DateTime.now().millisecondsSinceEpoch.toString().substring(7);
    final invNumber = 'TZF-INV-$seq';
    final issuer = _issuerName(bank);
    final inv = TranzfaInvoice(
      id: 'inv_$seq',
      invoiceNumber: invNumber,
      customerName: customer,
      customerContact: _customerContactController.text.trim(),
      summary: _lineItems.first.description,
      items: List.of(_lineItems),
      totalAmount: _totalAmount,
      dueDateText: _dueDateOption,
      status: 'PENDING',
      createdAt: DateTime.now(),
      paymentLink: 'https://pay.tranzfa.ng/inv/$invNumber',
      businessName: issuer,
      notes: _notesController.text.trim(),
      businessLogoBytes: _logoBytes,
    );
    bank.addInvoice(inv);
    setState(() {
      _activeInvoice = inv;
      _isBuildingPdf = true;
    });

    try {
      final pdfBytes = await InvoicePdfService.buildInvoicePdfBytes(
        invoice: inv,
        issuerName: issuer,
        accountNumber: bank.ngnAccounts.first.accountNumber,
        logoBytes: inv.businessLogoBytes,
      );
      if (!mounted) return;
      setState(() {
        _activePdfBytes = pdfBytes;
        _isBuildingPdf = false;
      });
      final savedPath = await InvoicePdfService.saveInvoicePdf(
        pdfBytes: pdfBytes,
        invoiceNumber: inv.invoiceNumber,
      );
      if (!mounted) return;
      setState(() => _activePdfPath = savedPath);
    } finally {
      if (mounted && _isBuildingPdf) {
        setState(() => _isBuildingPdf = false);
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('PDF invoice $invNumber generated and ready to share!'),
      ),
    );
  }

  Future<void> _rebuildActivePdfIfNeeded() async {
    final active = _activeInvoice;
    if (active == null) return;
    final updated = TranzfaInvoice(
      id: active.id,
      invoiceNumber: active.invoiceNumber,
      customerName: active.customerName,
      customerContact: active.customerContact,
      summary: active.summary,
      items: active.items,
      totalAmount: active.totalAmount,
      dueDateText: active.dueDateText,
      status: active.status,
      createdAt: active.createdAt,
      paymentLink: active.paymentLink,
      businessName: _issuerName(
        Provider.of<BankingService>(context, listen: false),
      ),
      notes: _notesController.text.trim().isNotEmpty
          ? _notesController.text.trim()
          : active.notes,
      businessLogoBytes: _logoBytes,
    );
    final bytes = await _ensurePdfForInvoice(updated);
    if (!mounted) return;
    setState(() {
      _activeInvoice = updated;
      _activePdfBytes = bytes;
    });
  }

  Future<Uint8List> _ensurePdfForInvoice(TranzfaInvoice inv) async {
    final bank = Provider.of<BankingService>(context, listen: false);
    return InvoicePdfService.buildInvoicePdfBytes(
      invoice: inv,
      issuerName: inv.businessName.trim().isNotEmpty
          ? inv.businessName
          : _issuerName(bank),
      accountNumber: bank.ngnAccounts.first.accountNumber,
      logoBytes: inv.businessLogoBytes ?? _logoBytes,
    );
  }

  Future<void> _shareInvoicePdf(TranzfaInvoice inv, BankingService bank) async {
    final pdfBytes = (_activeInvoice?.id == inv.id && _activePdfBytes != null)
        ? _activePdfBytes!
        : await _ensurePdfForInvoice(inv);
    if (!mounted) return;

    bank.setSuppressLifecycleLock(true);
    bool shared = false;
    try {
      shared = await InvoicePdfService.shareInvoicePdf(
        pdfBytes: pdfBytes,
        invoiceNumber: inv.invoiceNumber,
      );
    } finally {
      bank.setSuppressLifecycleLock(false);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          shared
              ? 'Sharing ${inv.invoiceNumber}.pdf'
              : 'Could not open PDF share sheet on this device.',
        ),
      ),
    );
  }

  Future<void> _saveInvoicePdf(TranzfaInvoice inv) async {
    final pdfBytes = (_activeInvoice?.id == inv.id && _activePdfBytes != null)
        ? _activePdfBytes!
        : await _ensurePdfForInvoice(inv);
    final saved = await InvoicePdfService.saveInvoicePdf(
      pdfBytes: pdfBytes,
      invoiceNumber: inv.invoiceNumber,
    );
    if (!mounted) return;
    setState(() {
      _activePdfBytes = pdfBytes;
      _activePdfPath = saved;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved != null
              ? 'Saved PDF to $saved'
              : 'PDF ready (${(pdfBytes.length / 1024).toStringAsFixed(1)} KB).',
        ),
      ),
    );
  }

  Future<void> _openPdfPreviewSheet(
    TranzfaInvoice inv,
    BankingService bank,
    String nuban,
  ) async {
    final pdfBytes = (_activeInvoice?.id == inv.id && _activePdfBytes != null)
        ? _activePdfBytes!
        : await _ensurePdfForInvoice(inv);
    if (!mounted) return;
    setState(() => _activePdfBytes = pdfBytes);

    final t = TranzfaTokens.of(context);
    final logoBytes = inv.businessLogoBytes ?? _logoBytes;
    final issuer = inv.businessName.trim().isNotEmpty
        ? inv.businessName
        : _issuerName(bank);
    final isPaid = inv.status == 'PAID';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(modalCtx).size.height * 0.92,
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        decoration: BoxDecoration(
          color: t.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(top: BorderSide(color: t.border)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: t.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${inv.invoiceNumber}.pdf',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: t.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'A4 PDF Document • ${(pdfBytes.length / 1024).toStringAsFixed(1)} KB',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: t.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(modalCtx).pop(),
                    icon: Icon(Icons.close_rounded, color: t.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Flexible(
                child: SingleChildScrollView(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFD8E2F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // PDF Header Replica
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: const BoxDecoration(
                            color: Color(0xFF020B20),
                            border: Border(
                              bottom: BorderSide(
                                color: Color(0xFF0A468C),
                                width: 4,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              if (logoBytes != null) ...[
                                Container(
                                  width: 46,
                                  height: 46,
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Image.memory(
                                    logoBytes,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.business_rounded,
                                      color: Color(0xFF0A468C),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      issuer,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const Text(
                                      'Business Invoice • Tranzfa Bank',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: Color(0xFFC2D9F5),
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  const Text(
                                    'INVOICE',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    isPaid ? 'PAID' : 'PENDING',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: isPaid
                                          ? const Color(0xFF8CF2B8)
                                          : const Color(0xFFA6D6FF),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF4F6FA),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFFD8E2F0),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'ISSUED FROM',
                                            style: TextStyle(
                                              color: Color(0xFF51637D),
                                              fontSize: 9,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            issuer,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Color(0xFF081A38),
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            'NUBAN: $nuban',
                                            style: const TextStyle(
                                              color: Color(0xFF384A66),
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'BILL TO',
                                            style: TextStyle(
                                              color: Color(0xFF51637D),
                                              fontSize: 9,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            inv.customerName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Color(0xFF081A38),
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            inv.dueDateText,
                                            style: const TextStyle(
                                              color: Color(0xFF0A468C),
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                color: const Color(0xFFEAF0F8),
                                child: const Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'ITEM',
                                        style: TextStyle(
                                          color: Color(0xFF081A38),
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'AMOUNT',
                                      style: TextStyle(
                                        color: Color(0xFF081A38),
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              ...inv.items.map(
                                (item) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: const BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                        color: Color(0xFFD8E2F0),
                                        width: 0.6,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${item.description} (${item.quantity}x)',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(0xFF081A38),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        _formatNaira(item.total),
                                        style: const TextStyle(
                                          color: Color(0xFF081A38),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0A468C),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'TOTAL DUE',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      _formatNaira(inv.totalAmount),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (inv.notes.trim().isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  'Notes: ${inv.notes}',
                                  style: const TextStyle(
                                    color: Color(0xFF384A66),
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Text(
                                'Transfer to $nuban (Tranzfa Bank) • ${inv.paymentLink}',
                                style: const TextStyle(
                                  color: Color(0xFF51637D),
                                  fontSize: 9.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.of(modalCtx).pop();
                        _saveInvoicePdf(inv);
                      },
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: t.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        'Save PDF',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        Navigator.of(modalCtx).pop();
                        bank.setSuppressLifecycleLock(true);
                        try {
                          await InvoicePdfService.openInvoicePdf(
                            pdfBytes: pdfBytes,
                            invoiceNumber: inv.invoiceNumber,
                          );
                        } finally {
                          bank.setSuppressLifecycleLock(false);
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: t.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        'Open PDF App',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(modalCtx).pop();
                        _shareInvoicePdf(inv, bank);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.tranzfaBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Share PDF',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _collectInstantPayment(TranzfaInvoice inv) {
    final bank = Provider.of<BankingService>(context, listen: false);
    final ok = bank.settleInvoicePayment(inv.id, payerName: inv.customerName);
    if (!ok) return;
    setState(() {});
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TransactionReceiptScreen(
          recipientName: inv.customerName,
          bankName: 'Invoice ${inv.invoiceNumber} Paid',
          amount: inv.totalAmount,
          transactionRef: inv.invoiceNumber,
          dateTimeText: 'Instant Settlement',
          transactionFee: '₦0.00',
          statusText: 'Successful',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bank = Provider.of<BankingService>(context);
    final nuban = bank.ngnAccounts.first.accountNumber;

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              TranzfaBackHeader(
                title: 'AI Invoice & Pay',
                trailing: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: t.jade.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: t.jade),
                  ),
                  child: Text(
                    'FREE',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.jade,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildAiDraftCard(t),
                      const SizedBox(height: 16),
                      _buildInvoiceFormCard(t),
                      const SizedBox(height: 16),
                      if (_activeInvoice != null) ...[
                        _buildGeneratedPaymentCard(
                          t,
                          bank,
                          _activeInvoice!,
                          nuban,
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (bank.invoices.isNotEmpty)
                        _buildRecentInvoicesCard(t, bank),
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

  Widget _buildAiDraftCard(TranzfaTokens t) {
    return TranzfaSurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, size: 18, color: t.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'AI Smart Invoice Draft',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Describe the work or sale in plain words and let Tranzfa AI draft your PDF invoice free of charge.',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textMuted,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('invoiceAiPromptInput'),
            controller: _aiPromptController,
            maxLines: 2,
            decoration: const InputDecoration(
              hintText: 'e.g. "Social media setup for Tunde, 85000"',
            ),
          ),
          const SizedBox(height: 12),
          TranzfaPrimaryButton(
            key: const Key('invoiceAiGenerateBtn'),
            label: _isDraftingAi ? 'Drafting with AI...' : 'Generate with AI',
            isLoading: _isDraftingAi,
            height: 46,
            onPressed: _isDraftingAi ? null : _runAiDraft,
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceFormCard(TranzfaTokens t) {
    return TranzfaSurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Invoice Details',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          // OPTIONAL BUSINESS LOGO UPLOADER
          InkWell(
            key: const Key('invoiceUploadLogoBtn'),
            borderRadius: BorderRadius.circular(14),
            onTap: _openLogoPickerSheet,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _logoBytes != null ? t.jade : t.border,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: t.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _logoBytes != null
                        ? Image.memory(
                            _logoBytes!,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => Icon(
                              Iconsax.image,
                              size: 20,
                              color: t.iconColor,
                            ),
                          )
                        : Icon(
                            Iconsax.gallery_add,
                            size: 20,
                            color: t.iconColor,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _logoBytes != null
                              ? 'Business Logo Attached'
                              : 'Upload Logo (Optional)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: t.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _logoBytes != null
                              ? (_logoFileName ?? 'Embedded in PDF header')
                              : 'PNG or JPG displayed on your PDF invoice',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: t.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_logoBytes != null)
                    IconButton(
                      key: const Key('invoiceRemoveLogoBtn'),
                      tooltip: 'Remove logo',
                      visualDensity: VisualDensity.compact,
                      onPressed: _removeLogo,
                      icon: Icon(Iconsax.trash, size: 18, color: t.crimson),
                    )
                  else
                    Icon(
                      Icons.upload_file_rounded,
                      size: 18,
                      color: t.textAccent,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _businessNameController,
            decoration: const InputDecoration(
              labelText: 'Business or Sender Name',
              hintText: 'Appears as issuer on PDF invoice',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _customerNameController,
            decoration: const InputDecoration(
              labelText: 'Customer Name',
              hintText: 'Enter customer or business name',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _customerContactController,
            decoration: const InputDecoration(
              labelText: 'Customer Phone or Email',
              hintText: '080... or email address',
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _dueDateOption,
            isExpanded: true,
            dropdownColor: t.card,
            decoration: const InputDecoration(labelText: 'Payment Due'),
            items: const [
              DropdownMenuItem(
                value: 'Due immediately',
                child: Text(
                  'Due immediately',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              DropdownMenuItem(
                value: 'Due in 3 days',
                child: Text(
                  'Due in 3 days',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              DropdownMenuItem(
                value: 'Due in 7 days',
                child: Text(
                  'Due in 7 days',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _dueDateOption = v);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _notesController,
            decoration: const InputDecoration(
              labelText: 'Notes / Terms (Optional)',
              hintText: 'e.g. Delivery upon confirmation',
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Line Items',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...List.generate(_lineItems.length, (i) {
            final item = _lineItems[i];
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: t.tileDecoration(radius: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: t.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${item.quantity} × ${_formatNaira(item.unitPrice)}',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: t.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _formatNaira(item.total),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textAccent,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close, size: 16, color: t.textMuted),
                    onPressed: () => setState(() => _lineItems.removeAt(i)),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _itemDescController,
                  decoration: const InputDecoration(
                    hintText: 'Add item description',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _itemPriceController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    hintText: '₦ Price',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Add line item',
                onPressed: _addLineItem,
                icon:
                    Icon(Icons.add_circle_rounded, color: t.textAccent, size: 28),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: t.tileDecoration(radius: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Invoice Total',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    _formatNaira(_totalAmount),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textPrimary,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TranzfaPrimaryButton(
            label: _isBuildingPdf
                ? 'Generating PDF Invoice...'
                : 'Create Invoice & Payment Link',
            trailingArrow: true,
            isLoading: _isBuildingPdf,
            onPressed: _isBuildingPdf ? null : _issueInvoice,
          ),
        ],
      ),
    );
  }

  Widget _buildGeneratedPaymentCard(
    TranzfaTokens t,
    BankingService bank,
    TranzfaInvoice inv,
    String nuban,
  ) {
    final isPaid = inv.status == 'PAID';
    final hasLogo = (inv.businessLogoBytes ?? _logoBytes) != null;
    final kbText = _activePdfBytes != null
        ? ' • ${(_activePdfBytes!.length / 1024).toStringAsFixed(1)} KB'
        : '';

    return TranzfaGradientCard(
      radius: 20,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  inv.invoiceNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isPaid
                      ? t.jade.withValues(alpha: 0.25)
                      : Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isPaid ? 'PAID' : 'AWAITING PAY',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _formatNaira(inv.totalAmount),
            style: const TextStyle(
              fontFamily: 'Inter',
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Bill To: ${inv.customerName} • NUBAN: $nuban',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              color: Colors.white.withValues(alpha: 0.82),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.picture_as_pdf_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${inv.invoiceNumber}.pdf$kbText',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        _activePdfPath != null
                            ? 'Saved: $_activePdfPath'
                            : (hasLogo
                                ? 'Formatted PDF with business logo'
                                : 'Formatted PDF document ready'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: Colors.white.withValues(alpha: 0.82),
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('invoiceViewPdfBtn'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => _openPdfPreviewSheet(inv, bank, nuban),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Iconsax.document_text, size: 14),
                      SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'View PDF',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  key: const Key('invoiceSharePdfBtn'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => _shareInvoicePdf(inv, bank),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Iconsax.share, size: 14),
                      SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Share PDF',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                key: const Key('invoiceSavePdfBtn'),
                tooltip: 'Save PDF',
                onPressed: () => _saveInvoicePdf(inv),
                style: IconButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.35),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Iconsax.document_download, size: 18),
              ),
            ],
          ),
          if (!isPaid) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.tranzfaCyan,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => _collectInstantPayment(inv),
                child: const Text(
                  'Receive Instant Pay',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRecentInvoicesCard(TranzfaTokens t, BankingService bank) {
    return TranzfaSurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recent Invoices',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          ...bank.invoices.take(5).map((inv) {
            final isPaid = inv.status == 'PAID';
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () async {
                  setState(() => _activeInvoice = inv);
                  final bytes = await _ensurePdfForInvoice(inv);
                  if (mounted) {
                    setState(() => _activePdfBytes = bytes);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: t.tileDecoration(radius: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              inv.customerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${inv.invoiceNumber} • ${inv.status}',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: isPaid ? t.jade : t.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        _formatNaira(inv.totalAmount),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
