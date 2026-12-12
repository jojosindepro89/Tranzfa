import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../models/BankingModels.dart';
import '../services/AiService.dart';
import '../services/BankingService.dart';
import '../theme/AppTheme.dart';
import '../widgets/TranzfaUi.dart';
import 'TransactionReceiptScreen.dart';

class InvoiceGeneratorScreen extends StatefulWidget {
  const InvoiceGeneratorScreen({super.key});

  @override
  State<InvoiceGeneratorScreen> createState() => _InvoiceGeneratorScreenState();
}

class _InvoiceGeneratorScreenState extends State<InvoiceGeneratorScreen> {
  final TextEditingController _aiPromptController = TextEditingController();
  final TextEditingController _customerNameController = TextEditingController();
  final TextEditingController _customerContactController =
      TextEditingController();
  final TextEditingController _itemDescController = TextEditingController();
  final TextEditingController _itemQtyController =
      TextEditingController(text: '1');
  final TextEditingController _itemPriceController = TextEditingController();

  final List<InvoiceLineItem> _lineItems = [];
  String _dueDateOption = 'Due immediately';
  bool _isDraftingAi = false;
  TranzfaInvoice? _activeInvoice;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _aiPromptController.dispose();
    _customerNameController.dispose();
    _customerContactController.dispose();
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
      businessName: bank.userFullName,
    );
    if (!mounted) return;
    setState(() => _isDraftingAi = false);

    if (res['success'] == true && res['draft'] is Map<String, dynamic>) {
      final draft = res['draft'] as Map<String, dynamic>;
      final client = draft['customerName']?.toString().trim() ?? '';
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
                ? 'AI drafted your Naira invoice cleanly.'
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

  void _issueInvoice() {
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
    );
    bank.addInvoice(inv);
    setState(() => _activeInvoice = inv);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Invoice $invNumber ready for instant payment!'),
      ),
    );
  }

  void _shareInvoice(TranzfaInvoice inv, BankingService bank) {
    final nuban = bank.ngnAccounts.first.accountNumber;
    final merchant =
        bank.userFullName.isNotEmpty ? bank.userFullName : 'Tranzfa Merchant';
    final text = StringBuffer()
      ..writeln('TRANZFA INSTANT INVOICE (${inv.invoiceNumber})')
      ..writeln('From: $merchant')
      ..writeln('Bill To: ${inv.customerName}')
      ..writeln('Amount Due: ${_formatNaira(inv.totalAmount)}')
      ..writeln('Due: ${inv.dueDateText}')
      ..writeln('Pay Immediately via NUBAN: $nuban (Tranzfa Bank)')
      ..writeln('Or Instant Pay Link: ${inv.paymentLink}');

    Clipboard.setData(ClipboardData(text: text.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Invoice & instant Naira payment link copied to share!'),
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
                        _buildGeneratedPaymentCard(t, bank, _activeInvoice!, nuban),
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
            'Describe the work or sale in plain words and let Tranzfa AI draft your invoice free of charge.',
            style: TextStyle(
              fontFamily: 'Inter',
              color: t.textMuted,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _aiPromptController,
            maxLines: 2,
            decoration: const InputDecoration(
              hintText: 'e.g. "Social media setup for Tunde, 85000"',
            ),
          ),
          const SizedBox(height: 12),
          TranzfaPrimaryButton(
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
            label: 'Create Invoice & Payment Link',
            trailingArrow: true,
            onPressed: _issueInvoice,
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
              const SizedBox(width: 8),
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
          const SizedBox(height: 6),
          Text(
            inv.paymentLink,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => _shareInvoice(inv, bank),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Iconsax.share, size: 14),
                      SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Share Link',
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
              if (!isPaid) ...[
                const SizedBox(width: 8),
                Expanded(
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
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ],
          ),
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
                onTap: () => setState(() => _activeInvoice = inv),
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
