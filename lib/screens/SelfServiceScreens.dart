import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../models/BankingModels.dart';
import '../services/ApiService.dart';
import '../services/BankingService.dart';
import '../services/CoreBankingService.dart';
import '../widgets/TranzfaUi.dart';
import 'KycOverviewScreen.dart';
import 'SendMoneyScreen.dart';

String _formatNaira(double amount) {
  final parts = amount.toStringAsFixed(0);
  final intPart = parts.replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]},',
  );
  return '₦$intPart';
}

// ── 1. SAVED BENEFICIARIES ──
class BeneficiariesScreen extends StatefulWidget {
  const BeneficiariesScreen({super.key});

  @override
  State<BeneficiariesScreen> createState() => _BeneficiariesScreenState();
}

class _BeneficiariesScreenState extends State<BeneficiariesScreen> {
  String _query = '';

  void _showAddBeneficiaryModal() {
    final nameController = TextEditingController();
    final acctController = TextEditingController();
    final banks = CoreBankingService.getCommercialBanks();
    String selectedBankName = banks.first.name;
    String selectedBankCode = banks.first.code;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final t = TranzfaTokens.of(ctx);
        return TranzfaModalDisposalScope(
          onDispose: () {
            nameController.dispose();
            acctController.dispose();
          },
          child: StatefulBuilder(
            builder: (ctx, setModal) => Container(
            padding: EdgeInsets.fromLTRB(
              20,
              18,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border(top: BorderSide(color: t.border)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Add Beneficiary',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: selectedBankName,
                  isExpanded: true,
                  dropdownColor: t.card,
                  items: banks
                      .map((b) => DropdownMenuItem(
                            value: b.name,
                            child: Text(b.name, overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      final b = banks.firstWhere((e) => e.name == v);
                      setModal(() {
                        selectedBankName = b.name;
                        selectedBankCode = b.code;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: acctController,
                  keyboardType: TextInputType.number,
                  maxLength: 10,
                  decoration: const InputDecoration(
                    counterText: '',
                    labelText: '10-digit Account Number',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Beneficiary Name',
                  ),
                ),
                const SizedBox(height: 18),
                TranzfaPrimaryButton(
                  label: 'Save Beneficiary',
                  onPressed: () {
                    final name = nameController.text.trim();
                    final acct = acctController.text.trim();
                    if (name.isEmpty || acct.length != 10) return;
                    Provider.of<BankingService>(context, listen: false)
                        .addBeneficiary(
                      BeneficiaryItem(
                        id: 'ben_${DateTime.now().microsecondsSinceEpoch}',
                        name: name,
                        accountNumber: acct,
                        bankCode: selectedBankCode,
                        bankName: selectedBankName,
                      ),
                    );
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
          ),
        ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final items = bankService.beneficiaries.where((b) {
      final q = _query.trim().toLowerCase();
      return q.isEmpty ||
          b.name.toLowerCase().contains(q) ||
          b.accountNumber.contains(q) ||
          b.bankName.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              TranzfaBackHeader(
                title: 'Saved Beneficiaries',
                trailing: IconButton(
                  onPressed: _showAddBeneficiaryModal,
                  icon: TranzfaSvgIcon('plus', size: 20, color: t.textAccent),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'Search name, account or bank',
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final b = items[idx];
                    return TranzfaSurfaceCard(
                      padding: const EdgeInsets.all(14),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SendMoneyScreen(
                            initialTab: b.isIntraBank ? 1 : 2,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: t.surface,
                            child: Text(
                              b.name[0].toUpperCase(),
                              style: TextStyle(
                                color: t.textAccent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  b.name,
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${b.bankName} • ${b.accountNumber}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                bankService.removeBeneficiary(b.id),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: t.textMuted,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 2. STANDING INSTRUCTIONS ──
class StandingInstructionsScreen extends StatelessWidget {
  const StandingInstructionsScreen({super.key});

  void _showCreateModal(BuildContext context) {
    final nameController = TextEditingController();
    final acctController = TextEditingController();
    final amtController = TextEditingController();
    String freq = 'Monthly';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final t = TranzfaTokens.of(ctx);
        return TranzfaModalDisposalScope(
          onDispose: () {
            nameController.dispose();
            acctController.dispose();
            amtController.dispose();
          },
          child: StatefulBuilder(
            builder: (ctx, setModal) => Container(
            padding: EdgeInsets.fromLTRB(
              20,
              18,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            decoration: BoxDecoration(
              color: t.card,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border(top: BorderSide(color: t.border)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'New Standing Instruction',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Recipient / Purpose',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: acctController,
                  keyboardType: TextInputType.number,
                  maxLength: 10,
                  decoration: const InputDecoration(
                    counterText: '',
                    labelText: 'Destination NUBAN Account',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amtController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    prefixText: '₦ ',
                    hintText: '0.00',
                    labelText: 'Recurring Amount',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: freq,
                  isExpanded: true,
                  dropdownColor: t.card,
                  items: const ['Weekly', 'Bi-Weekly', 'Monthly']
                      .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModal(() => freq = v);
                  },
                ),
                const SizedBox(height: 18),
                TranzfaPrimaryButton(
                  label: 'Activate Standing Order',
                  onPressed: () {
                    final amt = double.tryParse(amtController.text) ?? 0;
                    if (nameController.text.trim().isEmpty || amt <= 0) return;
                    Provider.of<BankingService>(context, listen: false)
                        .addStandingInstruction(
                      StandingInstructionItem(
                        id: 'SI-${DateTime.now().microsecondsSinceEpoch}',
                        recipientName: nameController.text.trim(),
                        accountNumber: acctController.text.trim().isEmpty
                            ? '0123456789'
                            : acctController.text.trim(),
                        bankName: 'Auto-Transfer Schedule',
                        amount: amt,
                        frequency: freq,
                        nextRunDate: 'Next cycle',
                      ),
                    );
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
          ),
        ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final items = bankService.standingInstructions;

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              TranzfaBackHeader(
                title: 'Standing Instructions',
                trailing: IconButton(
                  onPressed: () => _showCreateModal(context),
                  icon: TranzfaSvgIcon('plus', size: 20, color: t.textAccent),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  child: Column(
                    children: [
                      if (items.isEmpty)
                        TranzfaSurfaceCard(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            children: [
                              Icon(Iconsax.repeat, size: 36, color: t.textAccent),
                              const SizedBox(height: 12),
                              Text(
                                'No active standing instructions',
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Automate rent, family allowance, or recurring vendor transfers on a fixed schedule.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: t.textMuted,
                                  fontSize: 12.5,
                                ),
                              ),
                              const SizedBox(height: 16),
                              TranzfaPrimaryButton(
                                label: 'Create Standing Order',
                                onPressed: () => _showCreateModal(context),
                              ),
                            ],
                          ),
                        )
                      else
                        ...items.map((item) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: TranzfaSurfaceCard(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.recipientName,
                                            style: TextStyle(
                                              color: t.textPrimary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          Text(
                                            '${_formatNaira(item.amount)} • ${item.frequency} (${item.accountNumber})',
                                            style: TextStyle(
                                              color: t.textMuted,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Switch(
                                      value: item.isActive,
                                      activeColor: t.textAccent,
                                      onChanged: (_) => bankService
                                          .toggleStandingInstruction(item.id),
                                    ),
                                  ],
                                ),
                              ),
                            )),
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
}

// ── 3. SOFT TOKEN / mTOKEN 2FA ──
class SoftTokenScreen extends StatefulWidget {
  const SoftTokenScreen({super.key});

  @override
  State<SoftTokenScreen> createState() => _SoftTokenScreenState();
}

class _SoftTokenScreenState extends State<SoftTokenScreen> {
  Timer? _timer;
  int _secondsLeft = 30;

  @override
  void initState() {
    super.initState();
    _syncCountdown();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(_syncCountdown);
      }
    });
  }

  void _syncCountdown() {
    final sec = (DateTime.now().millisecondsSinceEpoch ~/ 1000) % 30;
    _secondsLeft = 30 - sec;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final otp = bankService.generateSoftTokenOtp();
    final spaced = '${otp.substring(0, 3)} ${otp.substring(3)}';

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              const TranzfaBackHeader(title: 'Soft Token (mToken 2FA)'),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  child: Column(
                    children: [
                      TranzfaGradientCard(
                        radius: 22,
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          children: [
                            Text(
                              'ONE-TIME AUTHORIZATION CODE',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.78),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              spaced,
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                color: Colors.white,
                                fontSize: 38,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 4,
                              ),
                            ),
                            const SizedBox(height: 14),
                            TranzfaProgressBar(value: _secondsLeft / 30.0),
                            const SizedBox(height: 8),
                            Text(
                              'Refreshes in ${_secondsLeft}s',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      TranzfaPrimaryButton(
                        label: 'Copy Token Code',
                        iconName: 'share',
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: otp));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Soft Token code copied'),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      TranzfaSurfaceCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        child: SwitchListTile(
                          value: bankService.softTokenEnabled,
                          activeColor: t.textAccent,
                          onChanged: bankService.setSoftTokenEnabled,
                          title: Text(
                            'Require Soft Token for High-Value Transfers',
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            'Protects transfers above ₦100,000 and limit changes',
                            style: TextStyle(color: t.textMuted, fontSize: 12),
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
    );
  }
}

// ── 4. TRANSACTION LIMITS ──
class TransactionLimitsScreen extends StatefulWidget {
  const TransactionLimitsScreen({super.key});

  @override
  State<TransactionLimitsScreen> createState() =>
      _TransactionLimitsScreenState();
}

class _TransactionLimitsScreenState extends State<TransactionLimitsScreen> {
  double? _dailyDraft;
  double? _singleDraft;

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final maxDaily = bankService.activeKycTierInfo.dailyLimit;
    final daily =
        (_dailyDraft ?? bankService.dailyTransferLimit).clamp(50000.0, maxDaily);
    final single = (_singleDraft ?? bankService.singleTransactionLimit)
        .clamp(10000.0, daily);

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              const TranzfaBackHeader(title: 'Transaction Limits'),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TranzfaSurfaceCard(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${bankService.activeKycTierInfo.title} Cap',
                              style: TextStyle(
                                color: t.textAccent,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Daily Bank Transfer Limit',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: t.textMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _formatNaira(daily),
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            Slider(
                              value: daily,
                              min: 50000,
                              max: maxDaily,
                              divisions: 10,
                              activeColor: t.textAccent,
                              onChanged: (v) => setState(() => _dailyDraft = v),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Single Transaction Limit',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: t.textMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _formatNaira(single),
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            Slider(
                              value: single,
                              min: 10000,
                              max: daily,
                              divisions: 10,
                              activeColor: t.textAccent,
                              onChanged: (v) => setState(() => _singleDraft = v),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      TranzfaPrimaryButton(
                        label: 'Save Transaction Limits',
                        onPressed: () {
                          bankService.updateTransactionLimits(
                            dailyLimit: daily,
                            singleLimit: single,
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Daily and single limits updated'),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      TranzfaSecondaryButton(
                        label: 'Upgrade KYC Tier for Higher Caps',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const KycOverviewScreen(),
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
    );
  }
}

// ── 5. DISPUTE & DISPENSATION ERRORS ──
class DisputesScreen extends StatefulWidget {
  const DisputesScreen({super.key});

  @override
  State<DisputesScreen> createState() => _DisputesScreenState();
}

class _DisputesScreenState extends State<DisputesScreen> {
  String _category = 'Failed Bank Transfer';
  final TextEditingController _refController = TextEditingController();
  final TextEditingController _amtController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ApiService.hasLiveSession) {
        Provider.of<BankingService>(context, listen: false)
            .refreshSupportHistory();
      }
    });
  }

  @override
  void dispose() {
    _refController.dispose();
    _amtController.dispose();
    _descController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              const TranzfaBackHeader(title: 'Dispute & Complaints'),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TranzfaSurfaceCard(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Issue Category',
                              style: TextStyle(color: t.textMuted, fontSize: 12),
                            ),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              value: _category,
                              isExpanded: true,
                              dropdownColor: t.card,
                              items: const [
                                'Failed Bank Transfer',
                                'ATM Dispense Error',
                                'POS / Web Debit Without Value',
                                'Bills / Airtime Not Credited',
                              ]
                                  .map((c) => DropdownMenuItem(
                                        value: c,
                                        child: Text(
                                          c,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _category = v);
                              },
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _refController,
                              decoration: const InputDecoration(
                                labelText: 'Transaction Reference',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _amtController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                prefixText: '₦ ',
                                labelText: 'Disputed Amount',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _descController,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Details',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      TranzfaPrimaryButton(
                        label: 'Log Dispute Ticket',
                        isLoading: _submitting,
                        onPressed: () async {
                          final ref = _refController.text.trim();
                          final amt = double.tryParse(_amtController.text) ?? 0;
                          if (ref.isEmpty || amt <= 0) return;
                          final messenger = ScaffoldMessenger.of(context);
                          setState(() => _submitting = true);
                          final res = await bankService.submitDisputeAsync(
                            reference: ref,
                            category: _category,
                            description: _descController.text.trim(),
                            amount: amt,
                          );
                          if (!mounted) return;
                          setState(() => _submitting = false);
                          if (res['success'] == true) {
                            _refController.clear();
                            _amtController.clear();
                            _descController.clear();
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Dispute ticket ${res['ticketId'] ?? ''} logged for review.',
                                ),
                              ),
                            );
                          } else {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  res['message']?.toString() ?? 'Could not submit dispute.',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                      if (bankService.disputeTickets.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        ...bankService.disputeTickets.map((d) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: TranzfaSurfaceCard(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${d.category} • ${d.reference}',
                                            style: TextStyle(
                                              color: t.textPrimary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          Text(
                                            _formatNaira(d.amount),
                                            style: TextStyle(
                                              color: t.textMuted,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      d.status,
                                      style: TextStyle(
                                        color: t.amber,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )),
                      ],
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
}
