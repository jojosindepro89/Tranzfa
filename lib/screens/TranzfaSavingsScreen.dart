import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../models/BankingModels.dart';
import '../services/ApiService.dart';
import '../services/BankingService.dart';
import '../widgets/TranzfaUi.dart';

class TranzfaSavingsScreen extends StatefulWidget {
  const TranzfaSavingsScreen({super.key});

  @override
  State<TranzfaSavingsScreen> createState() => _TranzfaSavingsScreenState();
}

class _TranzfaSavingsScreenState extends State<TranzfaSavingsScreen> {
  String _activeFilter = 'ALL'; // ALL, SAFELOCK, TARGET

  String _formatNaira(double amount) {
    final parts = amount.toStringAsFixed(2).split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '₦$intPart.${parts[1]}';
  }

  String _formatMonthYear(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  List<TranzfaSavingsPlan> _filteredPlans(List<TranzfaSavingsPlan> plans) {
    switch (_activeFilter) {
      case 'SAFELOCK':
        return plans.where((p) => p.type == SavingsPlanType.safeLock || p.isLocked).toList();
      case 'TARGET':
        return plans.where((p) => p.type == SavingsPlanType.target && !p.isLocked).toList();
      default:
        return plans;
    }
  }

  Future<void> _openCreateSavingsModal() async {
    final bankService = Provider.of<BankingService>(context, listen: false);
    final availableNgn = bankService.ngnAccounts.first.balance;

    final titleController = TextEditingController();
    final targetController = TextEditingController(text: '200000');
    final depositController = TextEditingController(
      text: availableNgn >= 20000 ? '20000' : '',
    );

    SavingsPlanType planType = SavingsPlanType.safeLock;
    bool isLocked = true;
    int selectedMonths = 6;
    DateTime now = DateTime.now();
    DateTime maturityDate = DateTime(now.year, now.month + selectedMonths, now.day);
    String? errorText;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        final t = TranzfaTokens.of(modalCtx);
        return TranzfaModalDisposalScope(
          onDispose: () {
            titleController.dispose();
            targetController.dispose();
            depositController.dispose();
          },
          child: StatefulBuilder(
            builder: (ctx, setModalState) {
              final penaltyPercent = isLocked
                  ? TranzfaSavingsPlan.recommendedPenaltyPercentForMonths(
                      selectedMonths,
                    )
                  : 0.0;
              final parsedDeposit = double.tryParse(
                    depositController.text.replaceAll(',', '').trim(),
                  ) ??
                  0.0;
              final projectedFee = parsedDeposit * (penaltyPercent / 100.0);

              return Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.9,
                ),
                padding: EdgeInsets.only(
                  top: 16,
                  left: 20,
                  right: 20,
                  bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
                ),
                decoration: BoxDecoration(
                  color: t.card,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(26)),
                  border: Border(top: BorderSide(color: t.border)),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: t.border,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Start Tranzfa Savings',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Set a target month and choose SafeLock to keep funds untouchable until maturity.',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // PLAN TYPE SELECTOR
                      Row(
                        children: [
                          Expanded(
                            child: _modeChip(
                              t: t,
                              key: const Key('savingsModeSafeLock'),
                              title: 'Tranzfa SafeLock',
                              subtitle: 'Fixed untouchable lock',
                              icon: Iconsax.lock_1,
                              selected: planType == SavingsPlanType.safeLock,
                              onTap: () => setModalState(() {
                                planType = SavingsPlanType.safeLock;
                                isLocked = true;
                                errorText = null;
                              }),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _modeChip(
                              t: t,
                              key: const Key('savingsModeTarget'),
                              title: 'Tranzfa Target',
                              subtitle: 'Flexible goal vault',
                              icon: Iconsax.flag,
                              selected: planType == SavingsPlanType.target,
                              onTap: () => setModalState(() {
                                planType = SavingsPlanType.target;
                                isLocked = false;
                                errorText = null;
                              }),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 14),
                      Text(
                        'SAVINGS NAME',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('savingsTitleInput'),
                        controller: titleController,
                        onChanged: (_) =>
                            setModalState(() => errorText = null),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: _inputDecoration(
                          t,
                          hintText: 'e.g. House Rent, Business Stock, Emergency',
                        ),
                      ),

                      const SizedBox(height: 14),
                      Text(
                        'TARGET AMOUNT (₦)',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('savingsTargetInput'),
                        controller: targetController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        onChanged: (_) =>
                            setModalState(() => errorText = null),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: _inputDecoration(
                          t,
                          hintText: '200000',
                          prefixText: '₦ ',
                        ),
                      ),

                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              'INITIAL DEPOSIT (₦)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Avail: ${_formatNaira(availableNgn)}',
                              maxLines: 1,
                              textAlign: TextAlign.end,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textAccent,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('savingsDepositInput'),
                        controller: depositController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        onChanged: (_) =>
                            setModalState(() => errorText = null),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: _inputDecoration(
                          t,
                          hintText: planType == SavingsPlanType.safeLock
                              ? 'Minimum ₦1,000 to lock'
                              : '0 or more',
                          prefixText: '₦ ',
                        ),
                      ),

                      const SizedBox(height: 14),
                      Text(
                        'TARGET MONTH & MATURITY DATE',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [3, 6, 9, 12].map((months) {
                          final active = selectedMonths == months;
                          return ChoiceChip(
                            key: Key('savingsMonths_$months'),
                            label: Text('$months Months'),
                            selected: active,
                            onSelected: (_) {
                              setModalState(() {
                                selectedMonths = months;
                                now = DateTime.now();
                                maturityDate = DateTime(
                                  now.year,
                                  now.month + months,
                                  now.day,
                                );
                              });
                            },
                            selectedColor: t.jade.withValues(alpha: 0.16),
                            backgroundColor: t.surface,
                            labelStyle: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight:
                                  active ? FontWeight.w700 : FontWeight.w500,
                              color: active ? t.textPrimary : t.textMuted,
                            ),
                            side: BorderSide(color: active ? t.jade : t.border),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        key: const Key('savingsPickMonthBtn'),
                        onPressed: () async {
                          final baseNow = DateTime.now();
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: maturityDate,
                            firstDate: baseNow.add(const Duration(days: 28)),
                            lastDate: DateTime(baseNow.year + 5, 12, 31),
                            helpText: 'Select target maturity month & date',
                          );
                          if (picked != null && ctx.mounted) {
                            final monthsDiff =
                                ((picked.year - baseNow.year) * 12) +
                                    (picked.month - baseNow.month);
                            setModalState(() {
                              maturityDate = picked;
                              selectedMonths = monthsDiff < 1 ? 1 : monthsDiff;
                            });
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: t.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_month_outlined,
                              size: 17,
                              color: t.textAccent,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Maturity: ${_formatMonthYear(maturityDate)} ($selectedMonths mo)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),
                      TranzfaSurfaceCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        radius: 14,
                        child: Column(
                          children: [
                            SwitchListTile.adaptive(
                              key: const Key('savingsLockSwitch'),
                              contentPadding: EdgeInsets.zero,
                              value: isLocked,
                              activeTrackColor: t.jade,
                              onChanged: (val) => setModalState(() {
                                isLocked = val;
                                if (val) planType = SavingsPlanType.safeLock;
                              }),
                              title: Text(
                                'Lock vault until ${_formatMonthYear(maturityDate)}',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                isLocked
                                    ? 'Untouchable before maturity. Breaking early deducts ${penaltyPercent.toStringAsFixed(0)}% fee.'
                                    : 'Unlocked target plan allows free withdrawal anytime (0% fee).',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textMuted,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                            if (isLocked) ...[
                              const Divider(height: 1),
                              Padding(
                                padding: const EdgeInsets.only(top: 8, bottom: 4),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.shield_outlined,
                                      size: 16,
                                      color: t.amber,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        parsedDeposit > 0
                                            ? 'Early break penalty before ${_formatMonthYear(maturityDate)}: ${penaltyPercent.toStringAsFixed(0)}% (${_formatNaira(projectedFee)} on ${_formatNaira(parsedDeposit)}).'
                                            : 'Early break fee: ${penaltyPercent.toStringAsFixed(0)}% (5% for 1–3m, 10% for 4–9m, 15% for 10+m).',
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          color: t.amber,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      if (errorText != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          errorText!,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: t.crimson,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      TranzfaPrimaryButton(
                        key: const Key('savingsConfirmCreateBtn'),
                        label: isLocked
                            ? 'Lock & Fund Savings'
                            : 'Create Target Savings',
                        onPressed: () {
                          final title = titleController.text.trim();
                          final target = double.tryParse(
                                targetController.text.replaceAll(',', '').trim(),
                              ) ??
                              0.0;
                          final deposit = double.tryParse(
                                depositController.text
                                    .replaceAll(',', '')
                                    .trim(),
                              ) ??
                              0.0;

                          if (title.isEmpty) {
                            setModalState(
                              () => errorText = 'Enter a name for this savings plan.',
                            );
                            return;
                          }
                          if (target <= 0) {
                            setModalState(
                              () => errorText = 'Enter a target savings amount.',
                            );
                            return;
                          }
                          if (isLocked && deposit < 1000) {
                            setModalState(
                              () => errorText =
                                  'SafeLock requires at least ₦1,000 initial deposit to lock.',
                            );
                            return;
                          }
                          if (deposit > availableNgn) {
                            setModalState(
                              () => errorText =
                                  'Insufficient balance in your Naira account (${_formatNaira(availableNgn)}).',
                            );
                            return;
                          }

                          final created = bankService.createSavingsPlan(
                            title: title,
                            type: planType,
                            targetAmount: target < deposit ? deposit : target,
                            initialDeposit: deposit,
                            maturityDate: maturityDate,
                            isLocked: isLocked,
                            earlyBreakPenaltyPercent: penaltyPercent,
                          );
                          if (created == null) {
                            setModalState(
                              () => errorText = 'Could not create savings plan.',
                            );
                            return;
                          }
                          Navigator.of(ctx).pop();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  isLocked
                                      ? '${created.title} SafeLocked until ${created.formattedMaturityMonth}.'
                                      : '${created.title} savings plan created.',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _openTopUpModal(TranzfaSavingsPlan plan) async {
    final bankService = Provider.of<BankingService>(context, listen: false);
    final availableNgn = bankService.ngnAccounts.first.balance;
    final amountController = TextEditingController(text: '10000');
    String? errorText;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        final t = TranzfaTokens.of(modalCtx);
        return TranzfaModalDisposalScope(
          onDispose: () => amountController.dispose(),
          child: StatefulBuilder(
            builder: (ctx, setModalState) => Container(
              padding: EdgeInsets.only(
                top: 16,
                left: 20,
                right: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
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
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: t.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Top Up ${plan.title}',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textPrimary,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Available Naira Balance: ${_formatNaira(availableNgn)}',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textMuted,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [5000, 10000, 25000, 50000].map((val) {
                      return ActionChip(
                        label: Text(_formatNaira(val.toDouble())),
                        onPressed: () => setModalState(() {
                          amountController.text = val.toString();
                          errorText = null;
                        }),
                        backgroundColor: t.surface,
                        side: BorderSide(color: t.border),
                        labelStyle: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('savingsTopUpAmountInput'),
                    controller: amountController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setModalState(() => errorText = null),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: _inputDecoration(
                      t,
                      hintText: 'Enter top-up amount',
                      prefixText: '₦ ',
                    ),
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorText!,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.crimson,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  TranzfaPrimaryButton(
                    key: const Key('savingsConfirmTopUpBtn'),
                    label: 'Move to ${plan.title}',
                    onPressed: () {
                      final amount = double.tryParse(
                            amountController.text.replaceAll(',', '').trim(),
                          ) ??
                          0.0;
                      if (amount <= 0) {
                        setModalState(
                          () => errorText = 'Enter a valid deposit amount.',
                        );
                        return;
                      }
                      if (amount > availableNgn) {
                        setModalState(
                          () => errorText =
                              'Insufficient Naira balance (${_formatNaira(availableNgn)}).',
                        );
                        return;
                      }
                      final ok = bankService.topUpSavingsPlan(plan.id, amount);
                      if (!ok) {
                        setModalState(
                          () => errorText = 'Top up failed. Check your balance.',
                        );
                        return;
                      }
                      Navigator.of(ctx).pop();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              '${_formatNaira(amount)} added to ${plan.title}.',
                            ),
                          ),
                        );
                      }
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

  Future<void> _openWithdrawModal(TranzfaSavingsPlan plan) async {
    final bankService = Provider.of<BankingService>(context, listen: false);
    final amountController =
        TextEditingController(text: plan.savedAmount.toStringAsFixed(0));
    final pinController = TextEditingController();
    String? errorText;
    bool isSubmitting = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        final t = TranzfaTokens.of(modalCtx);
        return TranzfaModalDisposalScope(
          onDispose: () {
            amountController.dispose();
            pinController.dispose();
          },
          child: StatefulBuilder(
            builder: (ctx, setModalState) {
              final now = DateTime.now();
              final isEarlyBreak = plan.isLocked && !plan.isMaturedAt(now);
              final penaltyPct = plan.effectivePenaltyPercentAt(now);
              final gross = double.tryParse(
                    amountController.text.replaceAll(',', '').trim(),
                  ) ??
                  0.0;
              final penaltyFee =
                  double.parse((gross * (penaltyPct / 100.0)).toStringAsFixed(2));
              final netCredited =
                  double.parse((gross - penaltyFee).toStringAsFixed(2));
              final daysLeft = plan.daysRemainingAt(now);

              return Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.9,
                ),
                padding: EdgeInsets.only(
                  top: 16,
                  left: 20,
                  right: 20,
                  bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
                ),
                decoration: BoxDecoration(
                  color: t.card,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(26)),
                  border: Border(top: BorderSide(color: t.border)),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: t.border,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Icon(
                            isEarlyBreak
                                ? Icons.warning_amber_rounded
                                : Icons.account_balance_wallet_outlined,
                            color: isEarlyBreak ? t.amber : t.jade,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              isEarlyBreak
                                  ? 'Break SafeLock Early?'
                                  : 'Withdraw from ${plan.title}',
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
                      const SizedBox(height: 6),
                      Text(
                        isEarlyBreak
                            ? 'This vault is locked until ${plan.formattedMaturityMonth} ($daysLeft days remaining). Breaking it early deducts ${penaltyPct.toStringAsFixed(0)}% from your withdrawn amount.'
                            : 'Plan balance: ${_formatNaira(plan.savedAmount)} • 0% withdrawal fee.',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: isEarlyBreak ? t.amber : t.textMuted,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'WITHDRAWAL AMOUNT (₦)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: TextButton(
                              onPressed: () => setModalState(() {
                                amountController.text =
                                    plan.savedAmount.toStringAsFixed(0);
                                errorText = null;
                              }),
                              child: Text(
                                'Full (${_formatNaira(plan.savedAmount)})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textAccent,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      TextField(
                        key: const Key('savingsWithdrawAmountInput'),
                        controller: amountController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        onChanged: (_) => setModalState(() => errorText = null),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: _inputDecoration(
                          t,
                          hintText: 'Amount to withdraw',
                          prefixText: '₦ ',
                        ),
                      ),
                      const SizedBox(height: 12),

                      TranzfaSurfaceCard(
                        padding: const EdgeInsets.all(14),
                        radius: 14,
                        borderColor: isEarlyBreak
                            ? t.amber.withValues(alpha: 0.6)
                            : t.border,
                        child: Column(
                          children: [
                            _breakdownRow(
                              'Gross Amount',
                              _formatNaira(gross),
                              t.textPrimary,
                            ),
                            const SizedBox(height: 8),
                            _breakdownRow(
                              isEarlyBreak
                                  ? 'Early Break Penalty (${penaltyPct.toStringAsFixed(0)}%)'
                                  : 'Withdrawal Fee (0%)',
                              isEarlyBreak
                                  ? '-${_formatNaira(penaltyFee)}'
                                  : _formatNaira(0),
                              isEarlyBreak ? t.crimson : t.jade,
                            ),
                            const Divider(height: 18),
                            _breakdownRow(
                              'Credited to Naira Account',
                              _formatNaira(netCredited < 0 ? 0 : netCredited),
                              t.jade,
                              isBold: true,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),
                      Text(
                        'ENTER 4-DIGIT TRANSACTION PIN',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        key: const Key('savingsWithdrawPinInput'),
                        controller: pinController,
                        keyboardType: TextInputType.number,
                        obscureText: true,
                        maxLength: 4,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        onChanged: (_) => setModalState(() => errorText = null),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 6,
                        ),
                        decoration: _inputDecoration(
                          t,
                          hintText: '••••',
                          counterText: '',
                        ),
                      ),

                      if (errorText != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          errorText!,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: t.crimson,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      TranzfaPrimaryButton(
                        key: const Key('savingsConfirmWithdrawBtn'),
                        label: isEarlyBreak
                            ? 'Confirm Early Break (-${penaltyPct.toStringAsFixed(0)}%)'
                            : 'Withdraw to Naira Account',
                        isLoading: isSubmitting,
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                final amount = double.tryParse(
                                      amountController.text
                                          .replaceAll(',', '')
                                          .trim(),
                                    ) ??
                                    0.0;
                                final pin = pinController.text.trim();
                                if (amount <= 0 || amount > plan.savedAmount) {
                                  setModalState(
                                    () => errorText =
                                        'Enter an amount up to ${_formatNaira(plan.savedAmount)}.',
                                  );
                                  return;
                                }
                                if (pin.length != 4) {
                                  setModalState(
                                    () => errorText = 'Enter your 4-digit PIN.',
                                  );
                                  return;
                                }

                                setModalState(() {
                                  isSubmitting = true;
                                  errorText = null;
                                });

                                bool pinValid;
                                if (ApiService.hasLiveSession &&
                                    !bankService.isDemoSession) {
                                  final verifyRes =
                                      await ApiService.verifyFactor3Pin(pin: pin);
                                  pinValid = verifyRes['success'] == true;
                                  if (!pinValid && ctx.mounted) {
                                    setModalState(() {
                                      isSubmitting = false;
                                      errorText = verifyRes['message']
                                              ?.toString() ??
                                          'Incorrect Transaction PIN.';
                                    });
                                    return;
                                  }
                                } else {
                                  pinValid =
                                      bankService.verifyTransactionPin(pin);
                                  if (!pinValid && ctx.mounted) {
                                    setModalState(() {
                                      isSubmitting = false;
                                      errorText = bankService
                                              .pinRateLimiter.isLocked
                                          ? 'PIN locked temporarily.'
                                          : 'Incorrect 4-digit PIN.';
                                    });
                                    return;
                                  }
                                }

                                final result =
                                    bankService.withdrawFromSavingsPlan(
                                  planId: plan.id,
                                  amount: amount,
                                );
                                if (!ctx.mounted) return;
                                setModalState(() => isSubmitting = false);

                                if (!result.success) {
                                  setModalState(
                                    () => errorText = result.message,
                                  );
                                  return;
                                }

                                Navigator.of(ctx).pop();
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(result.message)),
                                  );
                                }
                              },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _modeChip({
    required TranzfaTokens t,
    required Key key,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? t.jade.withValues(alpha: 0.14) : t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? t.jade : t.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: selected ? t.jade : t.textMuted),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                color: t.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                color: t.textMuted,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(
    TranzfaTokens t, {
    required String hintText,
    String? prefixText,
    String? counterText,
  }) {
    return InputDecoration(
      filled: true,
      fillColor: t.surface,
      isDense: true,
      hintText: hintText,
      prefixText: prefixText,
      counterText: counterText,
      hintStyle: TextStyle(
        fontFamily: 'Inter',
        color: t.textMuted.withValues(alpha: 0.6),
        fontSize: 13.5,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.jade, width: 1.4),
      ),
    );
  }

  Widget _breakdownRow(
    String label,
    String value,
    Color valueColor, {
    bool isBold = false,
  }) {
    final t = TranzfaTokens.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              color: isBold ? t.textPrimary : t.textMuted,
              fontSize: 12.5,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              color: valueColor,
              fontSize: isBold ? 14.5 : 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final allPlans = bankService.savingsPlans;
    final filtered = _filteredPlans(allPlans);

    return Scaffold(
      backgroundColor: t.bg,
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: Column(
            children: [
              const TranzfaBackHeader(title: 'Tranzfa Savings'),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // HERO SUMMARY CARD
                      TranzfaGradientCard(
                        radius: 24,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Iconsax.lock_1,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'TRANZFA SAFELOCK & TARGET VAULT',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: Colors.white.withValues(alpha: 0.8),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.9,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _formatNaira(bankService.totalSavingsBalance),
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  color: Colors.white,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.9,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _heroSubStat(
                                    'SafeLock Vaults',
                                    _formatNaira(
                                      bankService.lockedSavingsBalance,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _heroSubStat(
                                    'Target Goals',
                                    _formatNaira(
                                      bankService.targetSavingsBalance,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                key: const Key('savingsCreatePlanBtn'),
                                onPressed: _openCreateSavingsModal,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: const Color(0xFF0A2444),
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.add_rounded, size: 19),
                                    SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        'Create Target or SafeLock',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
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

                      const SizedBox(height: 18),

                      // FILTER CHIPS
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ('ALL', 'All Plans (${allPlans.length})'),
                          ('SAFELOCK', 'SafeLock'),
                          ('TARGET', 'Target'),
                        ].map((item) {
                          final code = item.$1;
                          final active = _activeFilter == code;
                          return ChoiceChip(
                            label: Text(item.$2),
                            selected: active,
                            onSelected: (_) =>
                                setState(() => _activeFilter = code),
                            selectedColor: t.jade.withValues(alpha: 0.16),
                            backgroundColor: t.card,
                            side: BorderSide(
                              color: active ? t.jade : t.border,
                            ),
                            labelStyle: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight:
                                  active ? FontWeight.w700 : FontWeight.w500,
                              color: active ? t.textPrimary : t.textMuted,
                            ),
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 16),

                      if (filtered.isEmpty)
                        TranzfaSurfaceCard(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            children: [
                              Icon(
                                Iconsax.lock_1,
                                size: 36,
                                color: t.jade,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'No savings plans here yet',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textPrimary,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Lock funds toward a target month with Tranzfa SafeLock or save flexibly with Target Goals.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: t.textMuted,
                                  fontSize: 12.5,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ...filtered.map((plan) => _buildPlanCard(t, plan)),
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

  Widget _heroSubStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontFamily: 'Inter',
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanCard(TranzfaTokens t, TranzfaSavingsPlan plan) {
    final now = DateTime.now();
    final matured = plan.isMaturedAt(now);
    final isLockedActive = plan.isLocked && !matured;
    final daysLeft = plan.daysRemainingAt(now);
    final penaltyPct = plan.effectivePenaltyPercentAt(now);

    final badgeLabel = plan.status == 'BROKEN'
        ? 'Broken'
        : (plan.status == 'COMPLETED'
            ? 'Completed'
            : (matured
                ? 'Matured'
                : (isLockedActive ? 'SafeLock' : 'Target')));
    final badgeColor = isLockedActive
        ? t.amber
        : (plan.status == 'BROKEN' ? t.crimson : t.jade);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TranzfaSurfaceCard(
        padding: const EdgeInsets.all(16),
        radius: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: t.iconBadgeDecoration(radius: 12),
                  child: Icon(
                    plan.isLocked ? Iconsax.lock_1 : Iconsax.flag,
                    size: 18,
                    color: t.iconColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        matured
                            ? 'Target Month: ${plan.formattedMaturityMonth} • Ready'
                            : 'Target: ${plan.formattedMaturityMonth} • $daysLeft days left',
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
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: badgeColor.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    badgeLabel,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: badgeColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    _formatNaira(plan.savedAmount),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Flexible(
                  child: Text(
                    'Goal ${_formatNaira(plan.targetAmount)}',
                    textAlign: TextAlign.end,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TranzfaProgressBar(value: plan.progress),
            if (isLockedActive && plan.savedAmount > 0) ...[
              const SizedBox(height: 10),
              Text(
                'Early withdrawal before ${plan.formattedMaturityMonth} deducts a ${penaltyPct.toStringAsFixed(0)}% lock-break penalty.',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: t.amber,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: Key('savingsTopUp_${plan.id}'),
                    onPressed: () => _openTopUpModal(plan),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: t.jade),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, size: 15, color: t.jade),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Top Up',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: t.jade,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (plan.savedAmount > 0) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      key: Key('savingsWithdraw_${plan.id}'),
                      onPressed: () => _openWithdrawModal(plan),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: isLockedActive ? t.amber : t.border,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isLockedActive
                                ? Iconsax.unlock
                                : Icons.arrow_upward_rounded,
                            size: 15,
                            color: isLockedActive ? t.amber : t.textPrimary,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              isLockedActive
                                  ? 'Break (${penaltyPct.toStringAsFixed(0)}%)'
                                  : 'Withdraw',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: isLockedActive ? t.amber : t.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
