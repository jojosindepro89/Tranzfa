import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/BankingModels.dart';
import '../services/BankingService.dart';
import '../widgets/TranzfaUi.dart';
import 'DashboardScreen.dart';
import 'ProfileScreen.dart';
import 'SelfServiceScreens.dart';
import 'SendMoneyScreen.dart';
import 'SupportCenterScreen.dart';
import 'TransactionReceiptScreen.dart';
import 'TranzfaGlobalScreen.dart';

class TransactionHistoryScreen extends StatefulWidget {
  const TransactionHistoryScreen({super.key});

  @override
  State<TransactionHistoryScreen> createState() =>
      _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState extends State<TransactionHistoryScreen> {
  String _selectedPeriod = 'Last 30 days';
  String _selectedCategoryFilter = 'All';
  String _searchQuery = '';
  bool _isSearching = false;

  String _formatNaira(double amount) {
    final parts = amount.toStringAsFixed(2).split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '$intPart.${parts[1]}';
  }

  String _dateLabel(DateTime ts) {
    final now = DateTime.now();
    if (ts.year == now.year && ts.month == now.month && ts.day == now.day) {
      return 'TODAY';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (ts.year == yesterday.year &&
        ts.month == yesterday.month &&
        ts.day == yesterday.day) {
      return 'YESTERDAY';
    }
    return '${ts.day.toString().padLeft(2, '0')}/${ts.month.toString().padLeft(2, '0')}/${ts.year}';
  }

  void _showFilterModal(String type) {
    final t = TranzfaTokens.of(context);
    final options = type == 'Period'
        ? const ['Last 7 days', 'Last 30 days', 'Last 90 days', 'All time']
        : const [
            'All',
            'Transfer',
            'Credit',
            'Invoice',
            'Bills',
            'Airtime',
            'Data',
            'Electricity',
            'Cardless',
            'Savings',
            'Gov & Tax',
            'Global Cash-Out',
            'Stablecoin',
            'Global Card',
            'FX Swap',
            'Global',
          ];

    showModalBottomSheet(
      context: context,
      backgroundColor: t.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Filter by $type',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                ...options.map((opt) => ListTile(
                      title: Text(opt, style: TextStyle(color: t.textPrimary)),
                      onTap: () {
                        setState(() {
                          if (type == 'Period') {
                            _selectedPeriod = opt;
                          } else {
                            _selectedCategoryFilter = opt;
                          }
                        });
                        Navigator.pop(context);
                      },
                    )),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TranzfaTokens.of(context);
    final bankService = Provider.of<BankingService>(context);

    final filtered = bankService.transactions.where((tx) {
      final q = _searchQuery.trim().toLowerCase();
      final matchesSearch = q.isEmpty ||
          tx.recipientName.toLowerCase().contains(q) ||
          tx.recipientTagOrIban.toLowerCase().contains(q) ||
          tx.category.toLowerCase().contains(q);
      final matchesCat = _selectedCategoryFilter == 'All' ||
          tx.category.toLowerCase() == _selectedCategoryFilter.toLowerCase();
      return matchesSearch && matchesCat;
    }).toList();

    final double totalOutflow = filtered
        .where((tx) =>
            !tx.isIncome &&
            tx.currencyCode == 'NGN' &&
            !(tx.category == 'Invoice' && tx.status == TransactionStatus.pending))
        .fold(0.0, (sum, tx) => sum + tx.amount);
    final double totalInflow = filtered
        .where((tx) => tx.isIncome && tx.currencyCode == 'NGN')
        .fold(0.0, (sum, tx) => sum + tx.amount);

    final Map<String, List<TransactionItem>> grouped = {};
    for (final tx in filtered) {
      grouped.putIfAbsent(_dateLabel(tx.timestamp), () => []).add(tx);
    }

    return Scaffold(
      backgroundColor: t.bg,
      extendBody: true,
      bottomNavigationBar: TranzfaHomeNavBar(
        currentIndex: 0,
        onSelect: (index) {
          switch (index) {
            case 0:
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const DashboardScreen()),
              );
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
        },
      ),
      body: TranzfaScaffoldBg(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              TranzfaBackHeader(
                title: _isSearching ? '' : 'Statements & History',
                onBack: () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) => const DashboardScreen(),
                      ),
                    );
                  }
                },
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isSearching)
                      SizedBox(
                        width: 170,
                        child: TextField(
                          autofocus: true,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            color: t.textPrimary,
                            fontSize: 14,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Search...',
                            hintStyle: TextStyle(color: t.textMuted),
                            isDense: true,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                          onChanged: (val) =>
                              setState(() => _searchQuery = val),
                        ),
                      ),
                    IconButton(
                      icon: Icon(
                        _isSearching ? Icons.close : Icons.search_rounded,
                        color: t.textAccent,
                        size: 20,
                      ),
                      onPressed: () {
                        setState(() {
                          _isSearching = !_isSearching;
                          if (!_isSearching) _searchQuery = '';
                        });
                      },
                    ),
                    IconButton(
                      icon: TranzfaSvgIcon(
                        'call',
                        size: 20,
                        color: t.textAccent,
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const SupportCenterScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 108),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TranzfaGradientCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Total Outflow ($_selectedPeriod)',
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          color: Colors.white
                                              .withValues(alpha: 0.85),
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          '₦${_formatNaira(totalOutflow)}',
                                          style: const TextStyle(
                                            fontFamily: 'Inter',
                                            color: Colors.white,
                                            fontSize: 28,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: -0.8,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Download e-Statement',
                                  onPressed: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Prepared $_selectedPeriod PDF statement (${filtered.length} entries).',
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const TranzfaSvgIcon(
                                    'download',
                                    size: 22,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Total Inflow: ₦${_formatNaira(totalInflow)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        color:
                                            Colors.white.withValues(alpha: 0.9),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${filtered.length} txns',
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color:
                                          Colors.white.withValues(alpha: 0.78),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          _buildFilterChip(
                            t: t,
                            label: _selectedPeriod,
                            isSelected: true,
                            onTap: () => _showFilterModal('Period'),
                          ),
                          const SizedBox(width: 8),
                          _buildFilterChip(
                            t: t,
                            label: _selectedCategoryFilter == 'All'
                                ? 'Category'
                                : _selectedCategoryFilter,
                            isSelected: _selectedCategoryFilter != 'All',
                            onTap: () => _showFilterModal('Category'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (grouped.isEmpty)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 40),
                            child: Text(
                              'No transactions found',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                color: t.textMuted,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        )
                      else
                        ...grouped.entries.map((entry) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: TranzfaSurfaceCard(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    entry.key,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      color: t.textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  ...entry.value.map(
                                    (tx) => _buildTransactionRow(t, tx),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: 8),
                      TranzfaSecondaryButton(
                        label: 'Log a transaction dispute',
                        height: 46,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const DisputesScreen(),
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

  Widget _buildFilterChip({
    required TranzfaTokens t,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: TranzfaSurfaceCard(
        highlighted: isSelected,
        radius: 14,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        onTap: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: isSelected ? Colors.white : t.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: isSelected ? Colors.white : t.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionRow(TranzfaTokens t, TransactionItem tx) {
    final isInvoicePending =
        tx.category == 'Invoice' && tx.status == TransactionStatus.pending;
    final isPending = tx.status == TransactionStatus.pending;
    final isDeclined = tx.status == TransactionStatus.declined;
    final timeStr =
        '${tx.timestamp.hour.toString().padLeft(2, '0')}:${tx.timestamp.minute.toString().padLeft(2, '0')}';
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => TransactionReceiptScreen(
            recipientName: tx.recipientName,
            bankName: tx.recipientTagOrIban,
            amount: tx.amount,
            currencySymbol: tx.currencySymbol,
            transactionRef: tx.id,
            dateTimeText: timeStr,
            transactionFee: '${tx.currencySymbol}0.00',
            statusText: isDeclined
                ? 'Declined'
                : (isInvoicePending
                    ? 'Invoice Issued'
                    : (isPending ? 'Held for Review' : 'Successful')),
          ),
        ),
      ),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.recipientName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: t.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$timeStr • ${tx.category} • ${tx.recipientTagOrIban}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      color: isDeclined ? t.crimson : t.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${isInvoicePending ? '' : (tx.isIncome ? '+' : '−')}${tx.currencySymbol}${_formatNaira(tx.amount)}',
              style: TextStyle(
                fontFamily: 'Inter',
                color: isDeclined
                    ? t.crimson
                    : (isInvoicePending
                        ? t.textAccent
                        : (tx.isIncome ? t.jade : t.textAccent)),
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
