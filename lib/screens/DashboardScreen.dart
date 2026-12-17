import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../models/BankingModels.dart';
import '../services/ApiService.dart';
import '../services/BankingService.dart';
import '../services/VtuService.dart';
import '../theme/AppTheme.dart';
import '../widgets/TranzfaAccountDetailsModal.dart';
import '../widgets/TranzfaPinSetupModal.dart';
import '../widgets/TranzfaQuickLinkLogos.dart';
import '../widgets/TranzfaRequestMoneyModal.dart';
import '../widgets/TranzfaUi.dart';
import 'BillsScreen.dart';
import 'CardlessWithdrawalScreen.dart';
import 'CardsScreen.dart';
import 'InvoiceGeneratorScreen.dart';
import 'KycOverviewScreen.dart';
import 'LifestyleCollectionsScreen.dart';
import 'NotificationsScreen.dart';
import 'TranzfaSavingsScreen.dart';
import 'PersonalDetailsScreen.dart';
import 'ProfileScreen.dart';
import 'SendMoneyScreen.dart';
import 'SupportCenterScreen.dart';
import 'TransactionHistoryScreen.dart';
import 'TransactionReceiptScreen.dart';
import 'TranzfaGlobalScreen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool? _localBalanceOverride;
  bool _accountInfoExpanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _promptPinSetupIfNeeded();
      if (!mounted) return;
      final bankService = Provider.of<BankingService>(context, listen: false);
      if (!bankService.isDemoSession && ApiService.hasLiveSession) {
        unawaited(bankService.refreshProfileFromServer());
        unawaited(bankService.refreshTransactions());
      }
    });
  }

  Future<void> _promptPinSetupIfNeeded() async {
    if (!mounted) return;
    final bankService = Provider.of<BankingService>(context, listen: false);
    if (!bankService.isLoggedIn ||
        bankService.isDemoSession ||
        bankService.isPinSet ||
        bankService.pinPromptShownThisSession ||
        bankService.requiresResumeUnlock ||
        !ApiService.hasLiveSession) {
      return;
    }
    bankService.markPinPromptShown();
    await showTranzfaPinSetupModal(context, isInitialSetup: true);
  }

  String _formatAmount(double amount) {
    final parts = amount.toStringAsFixed(2).split('.');
    final integerPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    return '$integerPart.${parts[1]}';
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  void _handleBottomNav(int index) {
    switch (index) {
      case 0:
        break;
      case 1:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => const SendMoneyScreen(asNavTab: true),
          ),
        );
        break;
      case 2:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => const TranzfaGlobalScreen(asNavTab: true),
          ),
        );
        break;
      case 3:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const ProfileScreen()),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);
    final ngnAccounts = bankService.ngnAccounts;
    final activeAcc = bankService.activeAccount.code == 'NGN'
        ? bankService.activeAccount
        : ngnAccounts.first;
    final isBalanceVisible =
        _localBalanceOverride ?? !bankService.hideBalancesByDefault;

    final firstName = bankService.userFirstName.trim().isNotEmpty
        ? bankService.userFirstName.trim()
        : 'there';
    final allTransactions = bankService.transactions;
    final pendingTxList = allTransactions
        .where((tx) =>
            tx.status == TransactionStatus.pending &&
            tx.category != 'Invoice' &&
            tx.currencyCode == 'NGN')
        .toList();

    return Scaffold(
      backgroundColor: t.bg,
      extendBody: true,
      floatingActionButton: const TranzfaFloatingAiButton(),
      bottomNavigationBar: TranzfaHomeNavBar(
        currentIndex: 0,
        onSelect: _handleBottomNav,
      ),
      body: TranzfaScaffoldBg(
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 132),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── TRANZFA PROFILE & ACTION TOP HEADER ──
                Row(
                  children: [
                    TranzfaProfileAvatar(
                      key: const Key('dashboardProfileAvatar'),
                      size: 42,
                      avatarBytes: bankService.userAvatarBytes,
                      showCameraBadge: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PersonalDetailsScreen(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const KycOverviewScreen(),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_greeting()}, $firstName',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textPrimary,
                                fontSize: 18.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.35,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: t.jade,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'Tier ${bankService.currentKycTier.index + 1} • ${bankService.userTag.isNotEmpty ? bankService.userTag : 'Tranzfa'}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: t.textMuted,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: isBalanceVisible ? 'Hide balance' : 'Show balance',
                      constraints:
                          const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(
                        () => _localBalanceOverride = !isBalanceVisible,
                      ),
                      icon: TranzfaSvgIcon(
                        'eye',
                        size: 20,
                        color: isBalanceVisible ? t.textMuted : t.textAccent,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Notifications',
                      constraints:
                          const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const NotificationsScreen(),
                        ),
                      ),
                      icon: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          TranzfaSvgIcon(
                            'bell',
                            size: 20,
                            color: t.textPrimary,
                          ),
                          Positioned(
                            right: -1,
                            top: -1,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppTheme.sapphireGlow,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Help & Support',
                      constraints:
                          const BoxConstraints(minWidth: 34, minHeight: 34),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const SupportCenterScreen(),
                        ),
                      ),
                      icon: TranzfaSvgIcon(
                        'call',
                        size: 19,
                        color: t.textAccent,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                if (pendingTxList.isNotEmpty) ...[
                  Builder(
                    builder: (context) {
                      final pendingTx = pendingTxList.first;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: TranzfaSurfaceCard(
                          borderColor: t.amber.withValues(alpha: 0.7),
                          padding: const EdgeInsets.all(14),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => TransactionReceiptScreen(
                                transactionRef: pendingTx.id,
                                amount: pendingTx.amount,
                                recipientName: pendingTx.recipientName,
                                bankName: pendingTx.recipientTagOrIban,
                                dateTimeText: 'Recent',
                                transactionFee: '₦10.75',
                                statusText: 'Held for Review',
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              TranzfaSvgIcon('lock', size: 18, color: t.amber),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Transfer of ₦${_formatAmount(pendingTx.amount)} is pending review.',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    color: t.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              TranzfaSvgIcon('chevron', size: 15, color: t.amber),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],

                // ── PURE NAIRA ACCOUNT HERO WITH COLLAPSIBLE NUBAN DRAWER ──
                TranzfaGradientCard(
                  radius: 24,
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const TranzfaMark(size: 22),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'NGN • ${activeAcc.name.toUpperCase()}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: Colors.white.withValues(alpha: 0.78),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            key: const Key('dashboardAccountInfoToggle'),
                            onTap: () => setState(
                              () => _accountInfoExpanded = !_accountInfoExpanded,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.22),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'Account Info',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    _accountInfoExpanded
                                        ? Icons.keyboard_arrow_up_rounded
                                        : Icons.keyboard_arrow_down_rounded,
                                    size: 15,
                                    color: Colors.white,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          isBalanceVisible
                              ? '₦ ${_formatAmount(activeAcc.balance)}'
                              : '₦ ••••••••',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            color: Colors.white,
                            fontSize: 33,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -1.0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (isBalanceVisible && activeAcc.accountNumber.isNotEmpty)
                        GestureDetector(
                          key: const Key('dashboardCopyAccountBtn'),
                          onTap: () {
                            Clipboard.setData(
                              ClipboardData(text: activeAcc.accountNumber),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Account number copied: ${activeAcc.accountNumber}',
                                ),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.18),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  activeAcc.accountNumber,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Iconsax.copy,
                                  size: 13,
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Text(
                          isBalanceVisible
                              ? 'Account pending'
                              : 'Tap eye icon above to reveal balance',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 11.5,
                          ),
                        ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        child: !_accountInfoExpanded
                            ? const SizedBox.shrink()
                            : Container(
                                key: const Key('dashboardAccountInfoDrawer'),
                                margin: const EdgeInsets.only(top: 12),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.14),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            activeAcc.routingOrIban,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'Inter',
                                              color: Colors.white
                                                  .withValues(alpha: 0.72),
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        GestureDetector(
                                          onTap: () =>
                                              Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  const KycOverviewScreen(),
                                            ),
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.white
                                                  .withValues(alpha: 0.16),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              bankService
                                                  .activeKycTierInfo.badgeText,
                                              style: const TextStyle(
                                                fontFamily: 'Inter',
                                                color: Colors.white,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            activeAcc.accountNumber.isNotEmpty
                                                ? activeAcc.accountNumber
                                                : 'Open details for NUBAN',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontFamily: 'Inter',
                                              color: Colors.white,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                        if (activeAcc.accountNumber.isNotEmpty)
                                          IconButton(
                                            tooltip: 'Copy account number',
                                            constraints: const BoxConstraints(
                                              minWidth: 30,
                                              minHeight: 30,
                                            ),
                                            padding: EdgeInsets.zero,
                                            visualDensity: VisualDensity.compact,
                                            icon: const Icon(
                                              Iconsax.copy,
                                              size: 16,
                                              color: Colors.white,
                                            ),
                                            onPressed: () {
                                              Clipboard.setData(
                                                ClipboardData(
                                                  text: activeAcc.accountNumber,
                                                ),
                                              );
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    '${activeAcc.name} number copied',
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        const SizedBox(width: 4),
                                        TextButton(
                                          style: TextButton.styleFrom(
                                            foregroundColor: Colors.white,
                                            backgroundColor: Colors.white
                                                .withValues(alpha: 0.14),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                          onPressed: () => showModalBottomSheet(
                                            context: context,
                                            isScrollControlled: true,
                                            backgroundColor: Colors.transparent,
                                            builder: (_) =>
                                                const TranzfaAccountDetailsModal(),
                                          ),
                                          child: const Text(
                                            'Account Details',
                                            style: TextStyle(
                                              fontFamily: 'Inter',
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _embeddedAction(
                              iconName: 'send',
                              label: 'Send',
                              isPrimary: true,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const SendMoneyScreen(),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _embeddedAction(
                              iconName: 'plus',
                              label: 'Add Money',
                              onTap: () => showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) =>
                                    const TranzfaAccountDetailsModal(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _embeddedAction(
                              iconName: 'deposit',
                              label: 'Request',
                              onTap: () => showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) =>
                                    const TranzfaRequestMoneyModal(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // ── 4 ROWS × 2 CARDS QUICK LINKS GRID ──
                TranzfaQuickLinksShowcase(
                  onOtherBanksTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const SendMoneyScreen(initialTab: 2),
                    ),
                  ),
                  onBillPaymentsTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const BillsScreen(
                        initialCategory: VtuCategory.electricity,
                      ),
                    ),
                  ),
                  onCardServicesTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CardsScreen(),
                    ),
                  ),
                  onAirtimeTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const BillsScreen(
                        initialCategory: VtuCategory.airtime,
                      ),
                    ),
                  ),
                  onSavingsTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const TranzfaSavingsScreen(),
                    ),
                  ),
                  onCardlessTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CardlessWithdrawalScreen(),
                    ),
                  ),
                  onGovTaxTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const LifestyleCollectionsScreen(),
                    ),
                  ),
                  onInvoiceTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const InvoiceGeneratorScreen(),
                    ),
                  ),
                ),

                const SizedBox(height: 22),

                // ── RECENT ACTIVITY IMMEDIATELY AFTER QUICK LINKS ──
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Recent activity',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          color: t.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const TransactionHistoryScreen(),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'See all',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              color: t.sapphireLink,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.north_east_rounded,
                            size: 13,
                            color: t.sapphireLink,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                TranzfaSurfaceCard(
                  padding: const EdgeInsets.all(14),
                  child: allTransactions.isEmpty
                      ? Text(
                          'Your transfers, bills, invoices, and crypto activity will appear here.',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: t.textMuted,
                            fontSize: 12.5,
                          ),
                        )
                      : Column(
                          children: allTransactions.take(6).map((tx) {
                            final isInvoicePending =
                                tx.category == 'Invoice' &&
                                tx.status == TransactionStatus.pending;
                            final isPending =
                                tx.status == TransactionStatus.pending;
                            final isIncome = tx.isIncome;
                            final amountColor = isInvoicePending
                                ? t.textAccent
                                : (isPending
                                    ? t.amber
                                    : (isIncome ? t.jade : t.crimson));
                            final timeLabel =
                                '${tx.timestamp.hour.toString().padLeft(2, '0')}:${tx.timestamp.minute.toString().padLeft(2, '0')}';

                            return InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => TransactionReceiptScreen(
                                    transactionRef: tx.id,
                                    amount: tx.amount,
                                    currencySymbol: tx.currencySymbol,
                                    recipientName: tx.recipientName,
                                    bankName: tx.recipientTagOrIban,
                                    dateTimeText: timeLabel,
                                    transactionFee: '${tx.currencySymbol}0.00',
                                    statusText: isInvoicePending
                                        ? 'Invoice Issued'
                                        : (isPending
                                            ? 'Pending Review'
                                            : 'Successful'),
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 7),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: t.iconBadgeDecoration(
                                        radius: 12,
                                      ),
                                      alignment: Alignment.center,
                                      child: TranzfaSvgIcon(
                                        isIncome ? 'deposit' : 'send',
                                        size: 18,
                                        color: isIncome
                                            ? t.jade
                                            : (isInvoicePending
                                                ? t.textAccent
                                                : t.iconColor),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            tx.recipientName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'Inter',
                                              color: t.textPrimary,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            isInvoicePending
                                                ? '${tx.recipientTagOrIban} · Issued'
                                                : (isPending
                                                    ? '${tx.recipientTagOrIban} · Pending'
                                                    : '${tx.category} • ${tx.recipientTagOrIban}'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'Inter',
                                              color: isPending && !isInvoicePending
                                                  ? t.amber
                                                  : t.textMuted,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '${isInvoicePending ? '' : (isIncome ? '+ ' : '− ')}${tx.currencySymbol}${_formatAmount(tx.amount)}',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color: amountColor,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _embeddedAction({
    required String iconName,
    required String label,
    required VoidCallback onTap,
    bool isPrimary = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          gradient: isPrimary ? AppTheme.brandButtonGradient : null,
          color: isPrimary ? null : Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isPrimary
                ? Colors.white.withValues(alpha: 0.24)
                : Colors.white.withValues(alpha: 0.16),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TranzfaSvgIcon(iconName, size: 15, color: Colors.white),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
