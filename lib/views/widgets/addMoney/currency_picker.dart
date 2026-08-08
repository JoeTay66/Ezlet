import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/services/currency_service.dart';
import 'package:fyptest1/data/app_colors.dart';

class CurrencyPickerWidget extends StatefulWidget {
  final List<Map<String, dynamic>> userCurrencies;
  final String title;
  final Function(String) onCurrencySelected;
  final String? lockedCurrency;

  const CurrencyPickerWidget({
    super.key,
    required this.userCurrencies,
    required this.title,
    required this.onCurrencySelected,
    this.lockedCurrency,
  });

  @override
  State<CurrencyPickerWidget> createState() => _CurrencyPickerWidgetState();
}

class _CurrencyPickerWidgetState extends State<CurrencyPickerWidget> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  List<CurrencyInfo> _allSupportedCurrencies = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSupportedCurrencies();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSupportedCurrencies() async {
    try {
      setState(() {
        _isLoading = true;
        _error = null;
      });

      final supportedCurrencies = await CurrencyService.getSupportedCurrencies();
      
      if (mounted) {
        setState(() {
          _allSupportedCurrencies = supportedCurrencies;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading supported currencies: $e');
      
      try {
        final fallbackCurrencies = CurrencyData.currencyData.entries.map((entry) {
          return CurrencyInfo(
            code: entry.key,
            name: entry.value['name']!,
            flagPath: entry.value['flag']!,
            exchangeRate: 1.0,
          );
        }).toList();
        
        if (mounted) {
          setState(() {
            _allSupportedCurrencies = fallbackCurrencies;
            _isLoading = false;
            _error = null;
          });
        }
      } catch (fallbackError) {
        if (mounted) {
          setState(() {
            _allSupportedCurrencies = [];
            _isLoading = false;
            _error = 'Failed to load currencies';
          });
        }
      }
    }
  }

  List<Map<String, dynamic>> get currentBalances {
    try {
      return widget.userCurrencies.map((currency) => {
        'code': currency['code'] ?? '',
        'name': CurrencyData.getCurrencyName(currency['code'] ?? ''),
        'flag': CurrencyData.getCurrencyFlag(currency['code'] ?? ''),
        'balance': currency['amount'] ?? '0.00',
      }).toList();
    } catch (e) {
      return [];
    }
  }

  List<Map<String, dynamic>> _filterCurrencies(List<Map<String, dynamic>> currencies) {
    if (_searchQuery.isEmpty) return currencies;
    
    try {
      return currencies.where((currency) {
        final code = (currency['code'] ?? '').toString().toLowerCase();
        final name = (currency['name'] ?? '').toString().toLowerCase();
        final query = _searchQuery.toLowerCase();
        
        return code.contains(query) || name.contains(query);
      }).toList();
    } catch (e) {
      return currencies;
    }
  }

  void _selectCurrency(String currencyCode) {
    try {
      if (currencyCode.isNotEmpty) {
        widget.onCurrencySelected(currencyCode);
        if (mounted) {
          Navigator.pop(context, currencyCode);
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    List<Map<String, dynamic>> filteredCurrentBalances;
    
    if (widget.lockedCurrency != null) {
      filteredCurrentBalances = currentBalances
          .where((balance) => balance['code'] == widget.lockedCurrency)
          .toList();
    } else {
      filteredCurrentBalances = _filterCurrencies(currentBalances);
    }
    
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        color: AppColors.getSurfaceColor(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 🌸 顶部的小拉条 (Drag Handle)
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 48,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.primaryPink.withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.title,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.getTextPrimaryColor(context),
                    letterSpacing: -0.5,
                  ),
                ),
                // 🌸 精致的关闭按钮
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.primaryPink.withOpacity(0.08),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(CupertinoIcons.xmark, size: 18, color: AppColors.primaryPink),
                  ),
                ),
              ],
            ),
          ),
          
          if (widget.lockedCurrency != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.primaryPink.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.primaryPink.withOpacity(0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(CupertinoIcons.lock_fill, size: 14, color: AppColors.primaryPink),
                    const SizedBox(width: 6),
                    Text(
                      'Adding to ${widget.lockedCurrency} account',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryPink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          
          if (widget.lockedCurrency == null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.getCardColor(context),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryPink.withOpacity(0.05),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                  border: Border.all(color: AppColors.primaryPink.withOpacity(0.1)),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  style: TextStyle(color: AppColors.getTextPrimaryColor(context), fontWeight: FontWeight.w500),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Search currency...',
                    hintStyle: TextStyle(
                      color: AppColors.getTextSecondaryColor(context).withOpacity(0.6),
                      fontSize: 15,
                    ),
                    prefixIcon: const Icon(CupertinoIcons.search, color: AppColors.primaryPink, size: 20),
                  ),
                ),
              ),
            ),
          ],

          // 内容区
          Expanded(
            child: _isLoading 
              ? const Center(child: CircularProgressIndicator(color: AppColors.primaryPink))
              : _error != null 
                ? _buildErrorState()
                : _buildCurrencyList(filteredCurrentBalances),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrencyList(List<Map<String, dynamic>> current) {
    if (current.isEmpty && _searchQuery.isNotEmpty && widget.lockedCurrency == null) {
      return _buildEmptyState();
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 40),
      physics: const BouncingScrollPhysics(),
      children: [
        if (current.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 12, left: 4),
            child: Text(
              widget.lockedCurrency != null ? 'Selected Account' : 'Your balances',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.getTextSecondaryColor(context),
                letterSpacing: 0.5,
              ),
            ),
          ),
          ...current.map((balance) => _buildCurrencyListItem(
            code: balance['code']!,
            name: balance['name']!,
            flag: balance['flag']!,
            balance: balance['balance'],
            isLocked: widget.lockedCurrency != null,
            onTap: () => _selectCurrency(balance['code']!),
          )),
          const SizedBox(height: 24),
        ],
      ],
    );
  }

  Widget _buildCurrencyListItem({
    required String code,
    required String name,
    required String flag,
    String? balance,
    required bool isLocked,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.getCardColor(context),
          gradient: isLocked ? LinearGradient(
            colors: [AppColors.primaryPink.withOpacity(0.08), AppColors.getCardColor(context)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ) : null,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isLocked 
                ? AppColors.primaryPink.withOpacity(0.3)
                : AppColors.primaryPink.withOpacity(0.05),
            width: isLocked ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryPink.withOpacity(isLocked ? 0.08 : 0.03),
              blurRadius: 15,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // 国旗框
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 5,
                    offset: const Offset(0, 2),
                  )
                ]
              ),
              child: ClipOval(
                child: Image.asset(
                  flag,
                  width: 50,
                  height: 50,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      color: AppColors.primaryPink.withOpacity(0.1),
                      child: const Icon(CupertinoIcons.flag, size: 24, color: AppColors.primaryPink),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(width: 16),
            
            // 货币信息
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    code,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.getTextPrimaryColor(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.getTextSecondaryColor(context),
                    ),
                  ),
                ],
              ),
            ),
            
            if (balance != null) ...[
              Text(
                balance,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.getTextPrimaryColor(context),
                ),
              ),
            ],
            
            if (isLocked) ...[
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primaryPink,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: AppColors.primaryPink.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 2))
                  ]
                ),
                child: const Icon(CupertinoIcons.checkmark_alt, color: Colors.white, size: 16),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.primaryPink.withOpacity(0.05),
              shape: BoxShape.circle,
            ),
            child: Icon(
              CupertinoIcons.search,
              size: 40,
              color: AppColors.primaryPink.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'No currencies found',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.getTextPrimaryColor(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Try searching for another country or code',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.getTextSecondaryColor(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(CupertinoIcons.exclamationmark_circle, size: 50, color: AppColors.primaryPink.withOpacity(0.5)),
          const SizedBox(height: 16),
          Text(_error!, style: TextStyle(color: AppColors.getTextSecondaryColor(context))),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _loadSupportedCurrencies,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryPink,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            child: const Text('Retry', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}