import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:provider/provider.dart';
import '../services/BankingService.dart';
import '../services/VtuService.dart';
import '../theme/AppTheme.dart';
import '../widgets/TranzfaUi.dart';
import '../widgets/VtuBrandLogo.dart';
import 'NotificationsScreen.dart';
import 'TransactionHistoryScreen.dart';

class BillsScreen extends StatefulWidget {
  final VtuCategory initialCategory;

  const BillsScreen({
    super.key,
    this.initialCategory = VtuCategory.airtime,
  });

  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  BankingService? _cachedBanking;
  BankingService get _banking =>
      _cachedBanking ??= Provider.of<BankingService>(context, listen: false);

  final TextEditingController _accountController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _packageSearchController = TextEditingController();

  late VtuCategory _selectedCategory;
  List<VtuProvider> _providers = [];
  VtuProvider? _selectedProvider;

  List<String> _planTypes = [];
  String? _selectedPlanType;
  List<VtuPackage> _packages = [];
  VtuPackage? _selectedPackage;
  bool _showAllPackages = false;

  String _meterType = 'prepaid';
  int? _selectedPresetAmount;

  bool _loadingProviders = false;
  bool _loadingPackages = false;
  bool _providersFetchAttempted = false;
  bool _packagesFetchAttempted = false;
  bool _verifyingCustomer = false;
  bool _submittingPayment = false;

  String? _verifiedCustomerName;
  String? _verificationError;
  String? _providerError;
  String? _packageError;
  String? _detectedNetworkSlug;
  String? _lastDetectedPrefix;
  bool _providerManuallyOverridden = false;

  static const List<int> _airtimePresets = [100, 200, 500, 1000, 2000, 5000];
  static const List<int> _electricityPresets = [
    1000,
    2000,
    5000,
    10000,
    15000,
    20000,
  ];

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    _loadCategoryData();
  }

  @override
  void dispose() {
    _accountController.dispose();
    _amountController.dispose();
    _packageSearchController.dispose();
    super.dispose();
  }

  List<VtuProvider> _cachedProvidersFor(VtuCategory category) {
    switch (category) {
      case VtuCategory.airtime:
        return VtuService.getAirtimeProviders();
      case VtuCategory.data:
        return VtuService.getDataProviders();
      case VtuCategory.electricity:
        return VtuService.getElectricityDiscos();
      case VtuCategory.cableTv:
        return VtuService.getCableProviders();
    }
  }

  Future<void> _loadCategoryData({bool forceRefresh = false}) async {
    final category = _selectedCategory;
    final cached = _cachedProvidersFor(category);

    setState(() {
      _providers = cached;
      _selectedProvider = cached.isNotEmpty ? cached.first : null;
      _planTypes = [];
      _selectedPlanType = null;
      _packages = [];
      _selectedPackage = null;
      _showAllPackages = false;
      _verifiedCustomerName = null;
      _verificationError = null;
      _providerError = null;
      _packageError = null;
      _packageSearchController.clear();
      _selectedPresetAmount = null;
      _amountController.clear();
      _detectedNetworkSlug = null;
      _lastDetectedPrefix = null;
      _providerManuallyOverridden = false;
      _loadingProviders = cached.isEmpty || forceRefresh;
      _providersFetchAttempted = cached.isNotEmpty && !forceRefresh;
    });

    if ((category == VtuCategory.airtime || category == VtuCategory.data) &&
        _accountController.text.trim().isNotEmpty) {
      _autoDetectNetworkProvider(_accountController.text, force: true);
    }

    if (_selectedProvider != null) {
      _loadProviderPackages(
        _selectedProvider!,
        forceRefresh: forceRefresh,
      );
    }

    if (cached.isEmpty || forceRefresh) {
      try {
        final fetched = await VtuService.fetchProviders(
          category,
          forceRefresh: forceRefresh,
        );
        if (!mounted || _selectedCategory != category) return;
        setState(() {
          _providers = fetched.isNotEmpty ? fetched : _cachedProvidersFor(category);
          if (_selectedProvider == null && _providers.isNotEmpty) {
            _selectedProvider = _providers.first;
          } else if (_selectedProvider != null &&
              !_providers.any((p) => p.code == _selectedProvider!.code)) {
            _selectedProvider = _providers.isNotEmpty ? _providers.first : null;
          }
          _loadingProviders = false;
          _providersFetchAttempted = true;
          _providerError = null;
        });
        if ((category == VtuCategory.airtime || category == VtuCategory.data) &&
            _accountController.text.trim().isNotEmpty) {
          _autoDetectNetworkProvider(_accountController.text, force: true);
        }
        if (_selectedProvider != null && _packages.isEmpty) {
          _loadProviderPackages(_selectedProvider!, forceRefresh: forceRefresh);
        }
      } catch (_) {
        if (!mounted || _selectedCategory != category) return;
        setState(() {
          _loadingProviders = false;
          _providersFetchAttempted = true;
          if (_providers.isEmpty) {
            _providerError = 'Unable to load providers right now';
          }
        });
      }
    }
  }

  Future<void> _loadProviderPackages(
    VtuProvider provider, {
    String? planType,
    bool forceRefresh = false,
  }) async {
    if (_selectedCategory != VtuCategory.data &&
        _selectedCategory != VtuCategory.cableTv) {
      setState(() {
        _planTypes = [];
        _selectedPlanType = null;
        _packages = [];
        _selectedPackage = null;
        _loadingPackages = false;
        _packageError = null;
      });
      return;
    }

    final category = _selectedCategory;
    List<String> cachedPlanTypes = [];
    String? activeType = planType;
    List<VtuPackage> cachedPackages = [];

    if (category == VtuCategory.data) {
      cachedPlanTypes = VtuService.getDataPlanTypes(provider.code);
      activeType ??= VtuService.activeDataPlanTypeFor(provider.code) ??
          (cachedPlanTypes.isNotEmpty ? cachedPlanTypes.first : null);
      cachedPackages = VtuService.getDataPlans(
        provider.code,
        planType: activeType,
      );
    } else {
      cachedPackages = VtuService.getCablePackages(provider.code);
    }

    setState(() {
      _planTypes = cachedPlanTypes;
      _selectedPlanType = activeType;
      _packages = cachedPackages;
      _selectedPackage = cachedPackages.isNotEmpty ? cachedPackages.first : null;
      _showAllPackages = false;
      _packageError = null;
      _loadingPackages = cachedPackages.isEmpty || forceRefresh;
      _packagesFetchAttempted = cachedPackages.isNotEmpty && !forceRefresh;
    });

    if (cachedPackages.isEmpty || forceRefresh) {
      try {
        final fetched = await VtuService.fetchPackages(
          category: category,
          providerCode: provider.code,
          planType: activeType,
          forceRefresh: forceRefresh,
        );
        if (!mounted ||
            _selectedCategory != category ||
            _selectedProvider?.code != provider.code) {
          return;
        }
        final refreshedTypes = category == VtuCategory.data
            ? VtuService.getDataPlanTypes(provider.code)
            : <String>[];
        final resolvedType = category == VtuCategory.data
            ? (activeType ??
                VtuService.activeDataPlanTypeFor(provider.code) ??
                (refreshedTypes.isNotEmpty ? refreshedTypes.first : null))
            : null;
        final resolvedPackages = fetched.isNotEmpty
            ? fetched
            : (category == VtuCategory.data
                ? VtuService.getDataPlans(provider.code, planType: resolvedType)
                : VtuService.getCablePackages(provider.code));

        setState(() {
          _planTypes = refreshedTypes;
          _selectedPlanType = resolvedType;
          _packages = resolvedPackages;
          _selectedPackage =
              resolvedPackages.isNotEmpty ? resolvedPackages.first : null;
          _loadingPackages = false;
          _packagesFetchAttempted = true;
          _packageError =
              resolvedPackages.isEmpty ? VtuService.lastPackageError : null;
        });
      } catch (_) {
        if (!mounted ||
            _selectedCategory != category ||
            _selectedProvider?.code != provider.code) {
          return;
        }
        setState(() {
          _loadingPackages = false;
          _packagesFetchAttempted = true;
          if (_packages.isEmpty) {
            _packageError = 'Unable to load packages right now';
          }
        });
      }
    }
  }

  void _selectCategory(VtuCategory category) {
    if (_selectedCategory == category) return;
    setState(() {
      _selectedCategory = category;
    });
    _loadCategoryData();
  }

  void _selectProvider(VtuProvider provider, {bool isManual = true}) {
    if (isManual) {
      _providerManuallyOverridden = true;
    }
    if (_selectedProvider?.code == provider.code) return;
    setState(() {
      _selectedProvider = provider;
      _verifiedCustomerName = null;
      _verificationError = null;
      _packageSearchController.clear();
    });
    _loadProviderPackages(provider);
  }

  void _autoDetectNetworkProvider(String rawPhone, {bool force = false}) {
    if (_selectedCategory != VtuCategory.airtime &&
        _selectedCategory != VtuCategory.data) {
      return;
    }
    final prefix = VtuService.extractNigerianNetworkPrefix(rawPhone);
    final slug = VtuService.detectNigerianNetworkSlug(rawPhone);

    if (rawPhone.trim().isEmpty || slug == null || prefix == null) {
      if (_detectedNetworkSlug != null ||
          _lastDetectedPrefix != null ||
          _providerManuallyOverridden) {
        setState(() {
          _detectedNetworkSlug = null;
          _lastDetectedPrefix = null;
          _providerManuallyOverridden = false;
        });
      }
      return;
    }

    final prefixChanged = prefix != _lastDetectedPrefix;
    setState(() {
      if (prefixChanged || force) {
        _providerManuallyOverridden = false;
        _lastDetectedPrefix = prefix;
      }
      _detectedNetworkSlug = slug;
    });

    if (!_providerManuallyOverridden) {
      final matched = VtuService.matchProviderForPhone(rawPhone, _providers);
      if (matched != null && matched.code != _selectedProvider?.code) {
        _selectProvider(matched, isManual: false);
      }
    }
  }

  void _selectPlanType(String planType) {
    final provider = _selectedProvider;
    if (provider == null || _selectedPlanType == planType) return;
    _loadProviderPackages(provider, planType: planType);
  }

  void _useMyNumber() {
    final phone = _banking.userPhone.trim();
    if (phone.isEmpty) {
      _showFeedback(
        'No saved phone number found on your profile',
        isError: true,
      );
      return;
    }
    setState(() {
      _accountController.text = phone;
      _verifiedCustomerName = null;
      _verificationError = null;
    });
    _autoDetectNetworkProvider(phone, force: true);
  }

  Future<void> _verifyAccount() async {
    final provider = _selectedProvider;
    if (provider == null) {
      _showFeedback('Select a service provider first', isError: true);
      return;
    }
    final account = _accountController.text.trim();
    if (account.isEmpty) {
      setState(() {
        _verificationError = _selectedCategory == VtuCategory.electricity
            ? 'Enter your meter number to verify'
            : 'Enter your SmartCard or IUC number to verify';
        _verifiedCustomerName = null;
      });
      return;
    }

    setState(() {
      _verifyingCustomer = true;
      _verificationError = null;
      _verifiedCustomerName = null;
    });

    final type = _selectedCategory == VtuCategory.electricity
        ? _meterType
        : 'smartcard';

    final res = await VtuService.validateCustomerAccount(
      serviceCode: provider.code,
      accountNumber: account,
      type: type,
    );

    if (!mounted) return;
    setState(() {
      _verifyingCustomer = false;
      if (res.isValid) {
        _verifiedCustomerName = _cleanLabel(res.customerName);
        _verificationError = null;
      } else {
        _verifiedCustomerName = null;
        _verificationError = _cleanLabel(
          res.errorMessage ?? 'Verification failed. Check details and try again',
        );
      }
    });
  }

  double get _payableAmount {
    if (_selectedCategory == VtuCategory.data ||
        _selectedCategory == VtuCategory.cableTv) {
      return _selectedPackage?.price ?? 0;
    }
    final raw = _amountController.text.replaceAll(',', '').trim();
    return double.tryParse(raw) ?? 0;
  }

  String _cleanLabel(String text) {
    return text.replaceAll(' - ', ' • ').replaceAll('-', ' ');
  }

  String _formatAmount(double amount) {
    final isWhole = amount == amount.truncateToDouble();
    final fixed = isWhole ? amount.toInt().toString() : amount.toStringAsFixed(2);
    final parts = fixed.split('.');
    final intPart = parts[0];
    final buf = StringBuffer();
    for (int i = 0; i < intPart.length; i++) {
      if (i > 0 && (intPart.length - i) % 3 == 0) {
        buf.write(',');
      }
      buf.write(intPart[i]);
    }
    if (parts.length > 1) {
      buf.write('.${parts[1]}');
    }
    return buf.toString();
  }

  String _categoryLabel(VtuCategory category) {
    switch (category) {
      case VtuCategory.airtime:
        return 'Airtime';
      case VtuCategory.data:
        return 'Data';
      case VtuCategory.electricity:
        return 'Electricity';
      case VtuCategory.cableTv:
        return 'Cable TV';
    }
  }

  IconData _categoryIcon(VtuCategory category) {
    switch (category) {
      case VtuCategory.airtime:
        return Iconsax.call;
      case VtuCategory.data:
        return Iconsax.wifi;
      case VtuCategory.electricity:
        return Iconsax.flash_1;
      case VtuCategory.cableTv:
        return Icons.live_tv_rounded;
    }
  }

  void _showFeedback(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_cleanLabel(message)),
        backgroundColor: isError ? Colors.redAccent : AppTheme.emeraldPrimary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _submitPayment() async {
    if (_submittingPayment) return;
    final provider = _selectedProvider;
    if (provider == null) {
      _showFeedback('Select a service provider first', isError: true);
      return;
    }

    final account = _accountController.text.trim();
    if (account.isEmpty) {
      _showFeedback(
        _selectedCategory == VtuCategory.airtime ||
                _selectedCategory == VtuCategory.data
            ? 'Enter a valid phone number'
            : _selectedCategory == VtuCategory.electricity
                ? 'Enter a meter number'
                : 'Enter a SmartCard or IUC number',
        isError: true,
      );
      return;
    }

    if ((_selectedCategory == VtuCategory.data ||
            _selectedCategory == VtuCategory.cableTv) &&
        _selectedPackage == null) {
      _showFeedback('Choose a package before paying', isError: true);
      return;
    }

    final amount = _payableAmount;
    if (!amount.isFinite || amount <= 0) {
      _showFeedback('Enter a valid amount', isError: true);
      return;
    }

    if (amount > _banking.singleTransactionLimit) {
      _showFeedback('Amount exceeds your single transaction limit', isError: true);
      return;
    }
    if (_banking.todaySpentNgn + amount > _banking.dailyTransferLimit) {
      _showFeedback('Payment exceeds your remaining daily limit', isError: true);
      return;
    }

    if (_banking.activeAccount.balance < amount) {
      _showFeedback('Insufficient wallet balance', isError: true);
      return;
    }

    setState(() => _submittingPayment = true);

    late VtuTransactionResult result;
    switch (_selectedCategory) {
      case VtuCategory.airtime:
        result = await VtuService.purchaseAirtime(
          phone: account,
          networkCode: provider.code,
          amount: amount,
          ported: _providerManuallyOverridden ? true : null,
        );
        break;
      case VtuCategory.data:
        result = await VtuService.purchaseDataBundle(
          phone: account,
          networkCode: provider.code,
          planId: _selectedPackage!.planId,
          planName: _selectedPackage!.name,
          amount: amount,
          ported: _providerManuallyOverridden ? true : null,
        );
        break;
      case VtuCategory.electricity:
        result = await VtuService.payElectricityBill(
          discoCode: provider.code,
          meterNumber: account,
          meterType: _meterType,
          amount: amount,
          customerPhone: _banking.userPhone,
        );
        break;
      case VtuCategory.cableTv:
        result = await VtuService.payCableTvSubscription(
          tvProviderCode: provider.code,
          smartcardNo: account,
          planId: _selectedPackage!.planId,
          planName: _selectedPackage!.name,
          amount: amount,
          customerPhone: _banking.userPhone,
        );
        break;
    }

    if (!mounted) return;

    if (!result.success) {
      setState(() => _submittingPayment = false);
      _showFeedback(result.message, isError: true);
      return;
    }

    final title = _cleanLabel(
      _selectedCategory == VtuCategory.airtime
          ? '${provider.name} Airtime'
          : _selectedCategory == VtuCategory.data
              ? '${provider.name} Data'
              : _selectedCategory == VtuCategory.electricity
                  ? '${provider.name} Power'
                  : '${provider.name} TV',
    );
    final subtitle = _cleanLabel(
      _selectedPackage != null
          ? '${_selectedPackage!.name} • $account'
          : account,
    );

    final beforeHistoryCount = _banking.billHistory.length;
    await _banking.executeVtuPayment(
      title: title,
      subtitle: subtitle,
      amount: amount,
      currencyCode: _banking.selectedCurrencyCode,
      category: _categoryLabel(_selectedCategory),
    );
    if (_banking.billHistory.length == beforeHistoryCount) {
      _banking.recordBillPayment(
        id: result.transactionId,
        title: title,
        subtitle: subtitle,
        amount: amount,
        category: _categoryLabel(_selectedCategory),
        currencySymbol: _banking.activeAccount.symbol,
      );
    }

    if (!mounted) return;
    setState(() => _submittingPayment = false);
    _showReceiptSheet(
      provider: provider,
      result: result,
      title: title,
      subtitle: subtitle,
      amount: amount,
    );
  }

  void _showReceiptSheet({
    required VtuProvider provider,
    required VtuTransactionResult result,
    required String title,
    required String subtitle,
    required double amount,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppTheme.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        final textColor = isDark ? Colors.white : AppTheme.lightTextPrimary;
        final subColor = isDark ? Colors.white60 : AppTheme.lightTextSecondary;
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 64,
                height: 64,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Center(
                      child: VtuBrandLogo.fromProvider(
                        provider,
                        size: 60,
                        showBorder: true,
                      ),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: AppTheme.emeraldAccent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isDark ? AppTheme.darkCard : Colors.white,
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.black,
                          size: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Payment Successful',
                style: TextStyle(
                  color: textColor,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${_banking.activeAccount.symbol}${_formatAmount(amount)}',
                style: const TextStyle(
                  color: AppTheme.emeraldAccent,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$title • $subtitle',
                textAlign: TextAlign.center,
                style: TextStyle(color: subColor, fontSize: 13),
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? AppTheme.obsidianBg : AppTheme.lightBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark
                        ? AppTheme.darkCardBorder
                        : AppTheme.lightCardBorder,
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Reference', style: TextStyle(color: subColor, fontSize: 12)),
                        Text(
                          result.reference,
                          style: TextStyle(
                            color: textColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    if (result.token != null && result.token!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Meter Token', style: TextStyle(color: subColor, fontSize: 12)),
                          GestureDetector(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: result.token!));
                              _showFeedback('Token copied to clipboard');
                            },
                            child: Row(
                              children: [
                                Text(
                                  result.token!,
                                  style: const TextStyle(
                                    color: AppTheme.emeraldAccent,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Iconsax.copy,
                                  size: 15,
                                  color: AppTheme.emeraldAccent,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.emeraldAccent,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Done',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _openProviderPickerSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppTheme.darkCard : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return TranzfaTextControllerScope(
          builder: (_, queryController) {
            return StatefulBuilder(
              builder: (ctx, setModalState) {
            final query = queryController.text.trim().toLowerCase();
            final filtered = _providers.where((p) {
              if (query.isEmpty) return true;
              return p.name.toLowerCase().contains(query) ||
                  p.code.toLowerCase().contains(query);
            }).toList();
            final textColor = isDark ? Colors.white : AppTheme.lightTextPrimary;
            final subColor =
                isDark ? Colors.white60 : AppTheme.lightTextSecondary;

            return DraggableScrollableSheet(
              initialChildSize: 0.72,
              minChildSize: 0.45,
              maxChildSize: 0.9,
              expand: false,
              builder: (_, scrollController) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                  child: Column(
                    children: [
                      Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white24 : Colors.black12,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Select ${_categoryLabel(_selectedCategory)} Provider',
                              style: TextStyle(
                                color: textColor,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: Icon(Icons.close_rounded, color: subColor),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: queryController,
                        onChanged: (_) => setModalState(() {}),
                        style: TextStyle(color: textColor, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: 'Search provider name',
                          hintStyle: TextStyle(color: subColor, fontSize: 14),
                          prefixIcon: Icon(
                            Iconsax.search_normal,
                            size: 18,
                            color: subColor,
                          ),
                          filled: true,
                          fillColor:
                              isDark ? AppTheme.obsidianBg : AppTheme.lightBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: isDark
                                  ? AppTheme.darkCardBorder
                                  : AppTheme.lightCardBorder,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: isDark
                                  ? AppTheme.darkCardBorder
                                  : AppTheme.lightCardBorder,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Expanded(
                        child: ListView.separated(
                          controller: scrollController,
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, index) {
                            final item = filtered[index];
                            final selected =
                                _selectedProvider?.code == item.code;
                            return InkWell(
                              onTap: () {
                                Navigator.pop(ctx);
                                _selectProvider(item);
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppTheme.emeraldAccent.withOpacity(0.14)
                                      : (isDark
                                          ? AppTheme.obsidianBg
                                          : AppTheme.lightBg),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: selected
                                        ? AppTheme.emeraldAccent
                                        : (isDark
                                            ? AppTheme.darkCardBorder
                                            : AppTheme.lightCardBorder),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    VtuBrandLogo.fromProvider(
                                      item,
                                      size: 42,
                                      showBorder: selected,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        _cleanLabel(item.name),
                                        style: TextStyle(
                                          color: textColor,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (selected)
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        color: AppTheme.emeraldAccent,
                                        size: 20,
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    _cachedBanking = Provider.of<BankingService>(context);
    final t = TranzfaTokens.of(context);
    final bgColor = t.bg;
    final cardColor = t.card;
    final borderColor = t.border;
    final textColor = t.textPrimary;
    final subColor = t.textMuted;

    String categorySvg(VtuCategory cat) {
      switch (cat) {
        case VtuCategory.airtime:
          return 'phone';
        case VtuCategory.data:
          return 'spark';
        case VtuCategory.electricity:
          return 'bolt';
        case VtuCategory.cableTv:
          return 'tv';
      }
    }

    return Scaffold(
      backgroundColor: bgColor,
      floatingActionButton: const TranzfaFloatingAiButton(),
      body: TranzfaScaffoldBg(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 96),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TranzfaGradientCard(
                  radius: 24,
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(t),
                      const SizedBox(height: 16),
                      Container(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                      const SizedBox(height: 14),
                      _buildCategorySwitcher(
                        t,
                        svgResolver: categorySvg,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _buildComposerCard(
                  t,
                  t.isDark,
                  borderColor,
                  textColor,
                  subColor,
                ),
                const SizedBox(height: 22),
                _buildScheduledSection(
                  t.isDark,
                  cardColor,
                  borderColor,
                  textColor,
                  subColor,
                ),
                _buildRecentSection(
                  t.isDark,
                  cardColor,
                  borderColor,
                  textColor,
                  subColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(TranzfaTokens t) {
    final active = _banking.activeAccount.code == 'NGN'
        ? _banking.activeAccount
        : _banking.ngnAccounts.first;
    return Row(
      children: [
        if (Navigator.of(context).canPop()) ...[
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: 'Back',
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Colors.white,
              size: 18,
            ),
          ),
          const SizedBox(width: 4),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Bills & Top Up',
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Instant airtime, data, power and TV',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Inter',
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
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
              const Icon(
                Iconsax.wallet_3,
                color: Colors.white,
                size: 15,
              ),
              const SizedBox(width: 5),
              Text(
                '₦${_formatAmount(active.balance)}',
                style: const TextStyle(
                  fontFamily: 'Inter',
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const NotificationsScreen()),
          ),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
            ),
            child: const Icon(
              Iconsax.notification,
              color: Colors.white,
              size: 16,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategorySwitcher(
    TranzfaTokens t, {
    String Function(VtuCategory)? svgResolver,
  }) {
    const categories = [
      VtuCategory.airtime,
      VtuCategory.data,
      VtuCategory.electricity,
      VtuCategory.cableTv,
    ];

    return Row(
      children: categories.map((cat) {
        final isSelected = _selectedCategory == cat;
        final svgName = svgResolver?.call(cat);
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: GestureDetector(
              onTap: () => _selectCategory(cat),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                decoration: BoxDecoration(
                  gradient: isSelected ? AppTheme.brandButtonGradient : null,
                  color: isSelected
                      ? null
                      : Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.35)
                        : Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (svgName != null)
                      TranzfaSvgIcon(
                        svgName,
                        size: 18,
                        color: isSelected
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.8),
                      )
                    else
                      Icon(
                        _categoryIcon(cat),
                        size: 18,
                        color: isSelected
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.8),
                      ),
                    const SizedBox(height: 5),
                    Text(
                      _categoryLabel(cat),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: isSelected
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.8),
                        fontSize: 10.5,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildComposerCard(
    TranzfaTokens t,
    bool isDark,
    Color borderColor,
    Color textColor,
    Color subColor,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TranzfaSurfaceCard(
          padding: const EdgeInsets.all(18),
          radius: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: t.isDark
                          ? Colors.white.withValues(alpha: 0.10)
                          : AppTheme.tranzfaBlue.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '1 • BILLER',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.iconColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildProviderSection(isDark, borderColor, textColor, subColor),
              const SizedBox(height: 16),
              _buildAccountInputSection(isDark, borderColor, textColor, subColor),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TranzfaSurfaceCard(
          padding: const EdgeInsets.all(18),
          radius: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: t.isDark
                          ? Colors.white.withValues(alpha: 0.10)
                          : AppTheme.tranzfaBlue.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '2 • VALUE',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        color: t.iconColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_selectedCategory == VtuCategory.airtime ||
                  _selectedCategory == VtuCategory.electricity)
                _buildAmountSection(isDark, borderColor, textColor, subColor)
              else
                _buildPackageSection(isDark, borderColor, textColor, subColor),
              const SizedBox(height: 18),
              _buildPrimaryPayButton(textColor),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProviderSection(
    bool isDark,
    Color borderColor,
    Color textColor,
    Color subColor,
  ) {
    final showSearchTrigger =
        _selectedCategory == VtuCategory.electricity || _providers.length > 4;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Select Provider',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (showSearchTrigger && _providers.isNotEmpty) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _openProviderPickerSheet,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Iconsax.search_normal,
                      size: 14,
                      color: AppTheme.emeraldAccent,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Browse all',
                      style: TextStyle(
                        color: AppTheme.emeraldAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (_loadingProviders && _providers.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
            decoration: BoxDecoration(
              color: isDark ? AppTheme.obsidianBg : AppTheme.lightBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.emeraldAccent,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Loading providers',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: subColor, fontSize: 13),
                  ),
                ),
              ],
            ),
          )
        else if (_providers.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
            decoration: BoxDecoration(
              color: isDark ? AppTheme.obsidianBg : AppTheme.lightBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(Icons.error_outline_rounded, color: subColor, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _providerError ?? 'No bill providers available yet',
                    style: TextStyle(color: subColor, fontSize: 13),
                  ),
                ),
                if (_providersFetchAttempted)
                  TextButton(
                    onPressed: () => _loadCategoryData(forceRefresh: true),
                    child: const Text(
                      'Retry',
                      style: TextStyle(
                        color: AppTheme.emeraldAccent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          )
        else
          SizedBox(
            height: 94,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _providers.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, index) {
                final item = _providers[index];
                final isSelected = _selectedProvider?.code == item.code;
                final activeOutline =
                    isDark ? Colors.white.withValues(alpha: 0.78) : AppTheme.tranzfaBlue;
                return GestureDetector(
                  onTap: () => _selectProvider(item),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 98,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : AppTheme.tranzfaIce)
                          : (isDark ? AppTheme.obsidianBg : AppTheme.lightBg),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isSelected ? activeOutline : borderColor,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        VtuBrandLogo.fromProvider(
                          item,
                          size: 44,
                          showBorder: isSelected,
                        ),
                        const SizedBox(height: 7),
                        Text(
                          _cleanLabel(item.name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: textColor,
                            fontSize: 11,
                            fontWeight:
                                isSelected ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildAccountInputSection(
    bool isDark,
    Color borderColor,
    Color textColor,
    Color subColor,
  ) {
    final isPhone = _selectedCategory == VtuCategory.airtime ||
        _selectedCategory == VtuCategory.data;
    final isElectricity = _selectedCategory == VtuCategory.electricity;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isElectricity) ...[
          Text(
            'Meter Type',
            style: TextStyle(
              color: textColor,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark ? AppTheme.obsidianBg : AppTheme.lightBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Expanded(child: _meterToggleChip('prepaid', 'Prepaid', subColor)),
                Expanded(child: _meterToggleChip('postpaid', 'Postpaid', subColor)),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                isPhone
                    ? 'Phone Number'
                    : isElectricity
                        ? 'Meter Number'
                        : 'SmartCard or IUC Number',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (isPhone) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _useMyNumber,
                child: const Text(
                  'Use My Number',
                  style: TextStyle(
                    color: AppTheme.emeraldAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _accountController,
                keyboardType: TextInputType.number,
                onChanged: (value) {
                  if (_verifiedCustomerName != null ||
                      _verificationError != null) {
                    setState(() {
                      _verifiedCustomerName = null;
                      _verificationError = null;
                    });
                  }
                  if (isPhone) {
                    _autoDetectNetworkProvider(value);
                  }
                },
                style: TextStyle(
                  color: textColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  hintText: isPhone
                      ? '0801 234 5678'
                      : isElectricity
                          ? 'Enter meter number'
                          : 'Enter SmartCard or IUC number',
                  hintStyle: TextStyle(color: subColor, fontSize: 14),
                  prefixIcon: _selectedProvider != null
                      ? Padding(
                          padding: const EdgeInsets.only(left: 12, right: 8),
                          child: VtuBrandLogo.fromProvider(
                            _selectedProvider!,
                            size: 28,
                          ),
                        )
                      : (isPhone && _detectedNetworkSlug != null
                          ? Padding(
                              padding: const EdgeInsets.only(left: 12, right: 8),
                              child: VtuBrandLogo(
                                name: VtuService.detectedNetworkDisplayName(
                                      _detectedNetworkSlug,
                                    ) ??
                                    _detectedNetworkSlug!,
                                code: _detectedNetworkSlug!,
                                category: _selectedCategory,
                                size: 28,
                              ),
                            )
                          : null),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 28,
                  ),
                  filled: true,
                  fillColor: isDark ? AppTheme.obsidianBg : AppTheme.lightBg,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppTheme.emeraldAccent),
                  ),
                ),
              ),
            ),
            if (!isPhone) ...[
              const SizedBox(width: 10),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _verifyingCustomer ? null : _verifyAccount,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.emeraldPrimary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: _verifyingCustomer
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Verify',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ],
          ],
        ),
        if (isPhone && _detectedNetworkSlug != null) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.emeraldAccent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppTheme.emeraldAccent.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                VtuBrandLogo(
                  name: VtuService.detectedNetworkDisplayName(
                        _detectedNetworkSlug,
                      ) ??
                      _detectedNetworkSlug!,
                  code: _detectedNetworkSlug!,
                  category: _selectedCategory,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Detected: ${VtuService.detectedNetworkDisplayName(_detectedNetworkSlug) ?? _detectedNetworkSlug!.toUpperCase()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.emeraldAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_providers.length > 1) ...[
                  const Spacer(),
                  Flexible(
                    child: Text(
                      'Tap another logo if ported',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: subColor, fontSize: 11),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ] else if (_verifiedCustomerName != null) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.emeraldAccent.withOpacity(0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppTheme.emeraldAccent.withOpacity(0.45),
              ),
            ),
            child: Row(
              children: [
                if (_selectedProvider != null) ...[
                  VtuBrandLogo.fromProvider(_selectedProvider!, size: 22),
                  const SizedBox(width: 8),
                ],
                const Icon(
                  Iconsax.shield_tick,
                  color: AppTheme.emeraldAccent,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Verified: $_verifiedCustomerName',
                    style: const TextStyle(
                      color: AppTheme.emeraldAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ] else if (_verificationError != null) ...[
          const SizedBox(height: 8),
          Text(
            _verificationError!,
            style: const TextStyle(
              color: Colors.redAccent,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }

  Widget _meterToggleChip(String value, String label, Color subColor) {
    final selected = _meterType == value;
    return GestureDetector(
      onTap: () {
        if (_meterType == value) return;
        setState(() {
          _meterType = value;
          _verifiedCustomerName = null;
          _verificationError = null;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppTheme.emeraldAccent : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? Colors.white : subColor,
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildAmountSection(
    bool isDark,
    Color borderColor,
    Color textColor,
    Color subColor,
  ) {
    final t = TranzfaTokens.of(context);
    final presets = _selectedCategory == VtuCategory.electricity
        ? _electricityPresets
        : _airtimePresets;
    const symbol = '₦';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Amount',
          style: TextStyle(
            color: textColor,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _amountController,
          keyboardType: TextInputType.number,
          onChanged: (val) {
            final parsed = int.tryParse(val.replaceAll(',', '').trim());
            setState(() {
              _selectedPresetAmount =
                  presets.contains(parsed) ? parsed : null;
            });
          },
          style: TextStyle(
            fontFamily: 'Inter',
            color: textColor,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
          decoration: InputDecoration(
            prefixText: '$symbol ',
            prefixStyle: TextStyle(
              color: t.iconColor,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
            hintText: 'Enter custom amount',
            hintStyle: TextStyle(color: subColor, fontSize: 14.5),
            filled: true,
            fillColor: t.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: borderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: AppTheme.tranzfaCyan, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: presets.map((preset) {
            final selected = _selectedPresetAmount == preset;
            return GestureDetector(
              onTap: () {
                setState(() {
                  _selectedPresetAmount = preset;
                  _amountController.text = preset.toString();
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  gradient: selected ? AppTheme.brandButtonGradient : null,
                  color: selected ? null : t.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: selected
                        ? (t.isDark
                            ? Colors.white.withValues(alpha: 0.35)
                            : AppTheme.tranzfaBlue)
                        : borderColor,
                    width: selected ? 1.3 : 1,
                  ),
                ),
                child: Text(
                  '$symbol${_formatAmount(preset.toDouble())}',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: selected ? Colors.white : textColor,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildPackageSection(
    bool isDark,
    Color borderColor,
    Color textColor,
    Color subColor,
  ) {
    final query = _packageSearchController.text.trim().toLowerCase();
    final filtered = _packages.where((pkg) {
      if (query.isEmpty) return true;
      return pkg.name.toLowerCase().contains(query) ||
          pkg.validity.toLowerCase().contains(query);
    }).toList();

    final visibleCount = _showAllPackages || filtered.length <= 6
        ? filtered.length
        : 6;
    final symbol = _banking.activeAccount.symbol;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_planTypes.isNotEmpty) ...[
          Text(
            'Plan Type',
            style: TextStyle(
              color: textColor,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _planTypes.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, index) {
                final type = _planTypes[index];
                final selected = _selectedPlanType == type;
                return GestureDetector(
                  onTap: () => _selectPlanType(type),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected
                          ? AppTheme.emeraldAccent
                          : (isDark ? AppTheme.obsidianBg : AppTheme.lightBg),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: selected ? AppTheme.emeraldAccent : borderColor,
                      ),
                    ),
                    child: Text(
                      _cleanLabel(type),
                      style: TextStyle(
                        color: selected ? Colors.black : subColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                _selectedCategory == VtuCategory.data
                    ? 'Choose Data Plan'
                    : 'Choose Bouquet',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (filtered.length > 6) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () =>
                    setState(() => _showAllPackages = !_showAllPackages),
                child: Text(
                  _showAllPackages
                      ? 'Show fewer plans'
                      : 'Show all ${filtered.length} plans',
                  style: const TextStyle(
                    color: AppTheme.emeraldAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        if (_packages.length > 6) ...[
          const SizedBox(height: 10),
          TextField(
            controller: _packageSearchController,
            onChanged: (_) => setState(() {}),
            style: TextStyle(color: textColor, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Filter plans',
              hintStyle: TextStyle(color: subColor, fontSize: 13),
              prefixIcon: Icon(Iconsax.search_normal, size: 16, color: subColor),
              filled: true,
              fillColor: isDark ? AppTheme.obsidianBg : AppTheme.lightBg,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: borderColor),
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (_selectedProvider == null)
          Text(
            'Select a provider to view available packages',
            style: TextStyle(color: subColor, fontSize: 13),
          )
        else if (_loadingPackages && _packages.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
            decoration: BoxDecoration(
              color: isDark ? AppTheme.obsidianBg : AppTheme.lightBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.emeraldAccent,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Loading packages',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: subColor, fontSize: 13),
                  ),
                ),
              ],
            ),
          )
        else if (filtered.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
            decoration: BoxDecoration(
              color: isDark ? AppTheme.obsidianBg : AppTheme.lightBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(Icons.error_outline_rounded, color: subColor, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _packageError ?? 'No packages available for this provider',
                    style: TextStyle(color: subColor, fontSize: 13),
                  ),
                ),
                if (_packagesFetchAttempted)
                  TextButton(
                    onPressed: () => _loadProviderPackages(
                      _selectedProvider!,
                      planType: _selectedPlanType,
                      forceRefresh: true,
                    ),
                    child: const Text(
                      'Retry',
                      style: TextStyle(
                        color: AppTheme.emeraldAccent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: visibleCount,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 112,
            ),
            itemBuilder: (_, index) {
              final pkg = filtered[index];
              final selected = _selectedPackage?.planId == pkg.planId;
              return GestureDetector(
                onTap: () => setState(() => _selectedPackage = pkg),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppTheme.emeraldAccent.withValues(alpha: 0.14)
                        : (isDark ? AppTheme.obsidianBg : AppTheme.lightBg),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selected ? AppTheme.emeraldAccent : borderColor,
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_selectedProvider != null) ...[
                            VtuBrandLogo.fromProvider(
                              _selectedProvider!,
                              size: 22,
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Text(
                              _cleanLabel(pkg.name),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: textColor,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '$symbol${_formatAmount(pkg.price)}',
                            style: const TextStyle(
                              color: AppTheme.emeraldAccent,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              _cleanLabel(pkg.validity),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: subColor, fontSize: 10),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildPrimaryPayButton(Color textColor) {
    final amount = _payableAmount;
    final symbol = _banking.activeAccount.symbol;
    final label = amount > 0
        ? 'Pay $symbol${_formatAmount(amount)}'
        : 'Pay Now';

    return TranzfaPrimaryButton(
      label: label,
      isLoading: _submittingPayment,
      onPressed: _submittingPayment ? null : _submitPayment,
    );
  }

  Widget _buildScheduledSection(
    bool isDark,
    Color cardColor,
    Color borderColor,
    Color textColor,
    Color subColor,
  ) {
    final scheduled = _banking.scheduledBills;
    if (scheduled.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Scheduled Bills',
          style: TextStyle(
            color: textColor,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        ...scheduled.map(
          (item) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 44,
                  height: 44,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      VtuBrandLogo.fromBill(
                        title: item.title,
                        subtitle: item.dueText,
                        category: item.category,
                        size: 42,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: AppTheme.emeraldAccent,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: cardColor,
                              width: 1.5,
                            ),
                          ),
                          child: const Icon(
                            Iconsax.repeat,
                            color: Colors.black,
                            size: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _cleanLabel(item.title),
                        style: TextStyle(
                          color: textColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _cleanLabel(item.dueText),
                        style: TextStyle(color: subColor, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${item.currencySymbol}${_formatAmount(item.amount)}',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _buildRecentSection(
    bool isDark,
    Color cardColor,
    Color borderColor,
    Color textColor,
    Color subColor,
  ) {
    final history = _banking.billHistory;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Recent Bill Payments',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: textColor,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (history.isNotEmpty) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const TransactionHistoryScreen(),
                  ),
                ),
                child: const Text(
                  'View All',
                  style: TextStyle(
                    color: AppTheme.emeraldAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (history.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(Iconsax.receipt_text, color: subColor, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'No recent bill payments',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: subColor, fontSize: 13),
                  ),
                ),
              ],
            ),
          )
        else
          ...history.take(5).map(
                (item) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      VtuBrandLogo.fromBill(
                        title: item.title,
                        subtitle: item.subtitle,
                        category: item.category,
                        size: 42,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _cleanLabel(item.title),
                              style: TextStyle(
                                color: textColor,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _cleanLabel(item.subtitle),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: subColor, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${item.currencySymbol}${_formatAmount(item.amount)}',
                        style: TextStyle(
                          color: textColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ],
    );
  }
}
