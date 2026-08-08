import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:image_picker/image_picker.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/contacts_service.dart';

class CreateBillPage extends StatefulWidget {
  final int userId;
  const CreateBillPage({super.key, required this.userId});

  @override
  State<CreateBillPage> createState() => _CreateBillPageState();
}

class _CreateBillPageState extends State<CreateBillPage> {
  int _step = 0;

  final _titleController = TextEditingController();
  String _currency = 'MYR';
  double _serviceChargePct = 0;
  double _taxPct = 0;

  List<Map<String, dynamic>> _items = [];

  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _invitedUsers = [];
  List<Map<String, dynamic>> _contacts = [];

  bool _scanning = false;
  bool _creating = false;
  bool _isLoadingContacts = true;

  // User wallets for currency picker
  List<Map<String, dynamic>> _userWallets = [];
  bool _loadingWallets = true;

  // Receipt image
  String? _receiptImageUrl;
  String? _receiptLocalPath;

  @override
  void initState() {
    super.initState();
    _fetchContacts();
    _loadUserWallets();
    _fetchRecentRecipients();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _searchController.dispose();
    for (final item in _items) {
      (item['nameController'] as TextEditingController).dispose();
      (item['priceController'] as TextEditingController).dispose();
      (item['qtyController'] as TextEditingController).dispose();
    }
    super.dispose();
  }

  Future<void> _fetchRecentRecipients() async {
    try {
      final recents = await ContactsService.getRecentRecipients(limit: 5);
      if (mounted) {
        setState(() {
          _recentRecipients = recents;
          _loadingRecent = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingRecent = false);
    }
  }

  Future<void> _doDbSearch() async {
    final q = _dbSearchCtrl.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _dbSearching = true;
      _dbSearchError = '';
      _dbResults = [];
    });
    try {
      final results = await ApiService.searchUsers(q);
      final filtered = results
          .where((u) =>
              u['id'] != widget.userId &&
              !_invitedUsers.any((inv) => inv['id'] == u['id']))
          .toList();
      if (mounted) {
        setState(() {
          _dbResults = filtered;
          _dbSearchError = filtered.isEmpty ? 'No user found for "$q"' : '';
          _dbSearching = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _dbSearchError = 'Search failed';
          _dbSearching = false;
        });
      }
    }
  }

  // ── Load user wallets for currency picker ───────────────────────────────────

  Future<void> _loadUserWallets() async {
    try {
      final accounts = await ApiService.getUserCurrencies(widget.userId);
      if (mounted) {
        setState(() {
          _userWallets = accounts
              .map((a) => {
                    'currency_code': a['currency_code'] as String,
                    'balance': (a['balance'] as num).toDouble(),
                  })
              .toList();
          // Default to first wallet currency
          if (_userWallets.isNotEmpty) {
            _currency = _userWallets.first['currency_code'] as String;
          }
          _loadingWallets = false;
        });
      }
    } catch (e) {
      debugPrint('Failed to load wallets: $e');
      if (mounted) setState(() => _loadingWallets = false);
    }
  }

  // ── Currency picker bottom sheet ────────────────────────────────────────────

  void _showCurrencyPicker() {
    final searchCtrl = TextEditingController();
    List<Map<String, dynamic>> filtered = List.from(_userWallets);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Container(
          height: MediaQuery.of(context).size.height * 0.6,
          decoration: BoxDecoration(
            color: AppColors.getSurfaceColor(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(children: [
            // Handle bar
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                color: AppColors.getDividerColor(context),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Header + search
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Select currency',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.getTextPrimaryColor(context))),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.getBackgroundColor(context),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TextField(
                        controller: searchCtrl,
                        style: TextStyle(
                            color: AppColors.getTextPrimaryColor(context)),
                        decoration: InputDecoration(
                          hintText: 'Search currency...',
                          hintStyle: TextStyle(
                              color: AppColors.getTextSecondaryColor(context)),
                          prefixIcon: Icon(CupertinoIcons.search,
                              size: 18,
                              color: AppColors.getTextSecondaryColor(context)),
                          border: InputBorder.none,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onChanged: (q) {
                          final lower = q.toLowerCase();
                          setSheet(() {
                            filtered = _userWallets.where((w) {
                              final code =
                                  (w['currency_code'] as String).toLowerCase();
                              final name = CurrencyData.getCurrencyName(
                                      w['currency_code'] as String)
                                  .toLowerCase();
                              return code.contains(lower) ||
                                  name.contains(lower);
                            }).toList();
                          });
                        },
                      ),
                    ),
                  ]),
            ),
            // Section label
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              color: AppColors.getBackgroundColor(context),
              child: Text('YOUR WALLETS',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      color: AppColors.getTextSecondaryColor(context))),
            ),
            // Currency list
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text('No wallet found',
                          style: TextStyle(
                              color: AppColors.getTextSecondaryColor(context))),
                    )
                  : ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => Divider(
                          height: 1,
                          thickness: 0.5,
                          color: AppColors.getDividerColor(context)),
                      itemBuilder: (_, i) {
                        final w = filtered[i];
                        final code = w['currency_code'] as String;
                        final balance = w['balance'] as double;
                        final isSelected = code == _currency;

                        return GestureDetector(
                          onTap: () {
                            setState(() => _currency = code);
                            Navigator.pop(ctx);
                          },
                          child: Container(
                            color: isSelected
                                ? AppColors.primaryPink.withOpacity(0.05)
                                : Colors.transparent,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 12),
                            child: Row(children: [
                              // Flag image
                              ClipOval(
                                child: Image.asset(
                                  CurrencyData.getCurrencyFlag(code),
                                  width: 36,
                                  height: 36,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    width: 36,
                                    height: 36,
                                    color:
                                        AppColors.primaryPink.withOpacity(0.1),
                                    child: const Icon(CupertinoIcons.flag,
                                        color: AppColors.primaryPink, size: 18),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              // Currency info
                              Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(code,
                                          style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                              color:
                                                  AppColors.getTextPrimaryColor(
                                                      context))),
                                      Text(CurrencyData.getCurrencyName(code),
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: AppColors
                                                  .getTextSecondaryColor(
                                                      context))),
                                    ]),
                              ),
                              // Balance
                              Text(
                                balance.toStringAsFixed(2),
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.getTextSecondaryColor(
                                        context)),
                              ),
                              const SizedBox(width: 10),
                              // Selected checkmark
                              if (isSelected)
                                Container(
                                  width: 20,
                                  height: 20,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primaryPink,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(CupertinoIcons.check_mark,
                                      size: 11, color: Colors.white),
                                )
                              else
                                const SizedBox(width: 20),
                            ]),
                          ),
                        );
                      },
                    ),
            ),
          ]),
        ),
      ),
    );
  }

  // ── Contacts ────────────────────────────────────────────────────────────────

  Future<void> _fetchContacts() async {
    try {
      final contacts = await ContactsService.getContacts();
      if (mounted) {
        setState(() {
          _contacts = contacts;
          _isLoadingContacts = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingContacts = false);
    }
  }

  // ── Receipt scanning ────────────────────────────────────────────────────────

  Future<void> _scanReceipt(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 90);
    if (picked == null) return;

    setState(() {
      _scanning = true;
      _receiptLocalPath = picked.path;
    });

    try {
      final result = await ApiService.scanReceipt(File(picked.path));
      if (result['success'] == true) {
        final data = result['data'];

        if (_titleController.text.isEmpty && data['title'] != null) {
          _titleController.text = data['title'];
        }

        final scannedItems = (data['items'] as List? ?? [])
            .map<Map<String, dynamic>>(
              (item) => {
                'name': item['name']?.toString() ?? '',
                'price': double.tryParse(item['price'].toString()) ?? 0.0,
                'quantity': int.tryParse(item['quantity'].toString()) ?? 1,
                'nameController':
                    TextEditingController(text: item['name']?.toString() ?? ''),
                'priceController': TextEditingController(
                    text: (double.tryParse(item['price'].toString()) ?? 0.0)
                        .toStringAsFixed(2)),
                'qtyController': TextEditingController(
                    text: (int.tryParse(item['quantity'].toString()) ?? 1)
                        .toString()),
              },
            )
            .toList();

        setState(() {
          _items = scannedItems;
          _serviceChargePct =
              double.tryParse(data['service_charge_pct'].toString()) ?? 0;
          _taxPct = double.tryParse(data['tax_pct'].toString()) ?? 0;
          _receiptImageUrl = result['receiptImageUrl'] as String?;
          _step = 1;
        });

        _showSnack('Receipt scanned! Please verify the items.');
      }
    } catch (e) {
      _showSnack('Failed to scan receipt: $e', isError: true);
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  void _addItem() {
    setState(() {
      _items.add({
        'name': '',
        'price': 0.0,
        'quantity': 1,
        'nameController': TextEditingController(),
        'priceController': TextEditingController(text: '0.00'),
        'qtyController': TextEditingController(text: '1'),
      });
    });
  }

  void _removeItem(int index) {
    final item = _items[index];
    (item['nameController'] as TextEditingController).dispose();
    (item['priceController'] as TextEditingController).dispose();
    (item['qtyController'] as TextEditingController).dispose();
    setState(() => _items.removeAt(index));
  }

  Future<void> _createBill() async {
    final validItems = _items
        .map((item) => {
              'name':
                  (item['nameController'] as TextEditingController).text.trim(),
              'price': double.tryParse(
                      (item['priceController'] as TextEditingController)
                          .text) ??
                  0.0,
              'quantity': int.tryParse(
                      (item['qtyController'] as TextEditingController).text) ??
                  1,
            })
        .where((item) =>
            item['name'].toString().isNotEmpty && (item['price'] as double) > 0)
        .toList();

    if (validItems.isEmpty) {
      _showSnack('Please add at least one item', isError: true);
      return;
    }

    setState(() => _creating = true);
    try {
      final result = await ApiService.createSplitBill(
        userId: widget.userId,
        title: _titleController.text.trim(),
        currencyCode: _currency,
        items: validItems,
        serviceChargePct: _serviceChargePct,
        taxPct: _taxPct,
        invitedUserIds: _invitedUsers.map((u) => u['id'] as int).toList(),
        receiptImageUrl: _receiptImageUrl,
      );

      if (!mounted) return;

      final billId = result['billId'] as String;
      final title = _titleController.text.trim();
      final currency = _currency;
      final scPct = _serviceChargePct;
      final tPct = _taxPct;
      final invCount = _invitedUsers.length;

      // Use push (not pushReplacement) so double-pop works correctly
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _CreatorItemSelectionPage(
            billId: billId,
            userId: widget.userId,
            billTitle: title,
            currency: currency,
            items: validItems,
            serviceChargePct: scPct,
            taxPct: tPct,
            invitedCount: invCount,
          ),
        ),
      );
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red : Colors.green,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  // ── Build ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: AppColors.getCardColor(context), shape: BoxShape.circle),
            child: Icon(CupertinoIcons.back,
                color: AppColors.getTextPrimaryColor(context)),
          ),
          onPressed: () {
            if (_step > 0) {
              setState(() => _step--);
            } else {
              Navigator.pop(context);
            }
          },
        ),
        title: Text(
          ['Bill Details', 'Add Items', 'Send To'][_step],
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.getTextPrimaryColor(context)),
        ),
      ),
      body: Column(
        children: [
          // Step indicator
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Row(
              children: List.generate(
                3,
                (i) => Expanded(
                  child: Row(children: [
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        height: 4,
                        decoration: BoxDecoration(
                          color: i <= _step
                              ? AppColors.primaryPink
                              : AppColors.getDividerColor(context),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    if (i < 2) const SizedBox(width: 4),
                  ]),
                ),
              ),
            ),
          ),

          Expanded(
            child: IndexedStack(
              index: _step,
              children: [
                _buildDetailsStep(),
                _buildItemsStep(),
                _buildSendStep(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Step 0: Details ─────────────────────────────────────────────────────────

  Widget _buildDetailsStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _scanButton(
                  icon: CupertinoIcons.camera,
                  label: 'Scan Receipt',
                  onTap: () => _scanReceipt(ImageSource.camera),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _scanButton(
                  icon: CupertinoIcons.photo,
                  label: 'From Gallery',
                  onTap: () => _scanReceipt(ImageSource.gallery),
                ),
              ),
            ],
          ),

          if (_scanning) ...[
            const SizedBox(height: 16),
            const Center(
              child: Column(children: [
                CircularProgressIndicator(color: AppColors.primaryPink),
                SizedBox(height: 8),
                Text('Scanning receipt with AI...'),
              ]),
            ),
          ],

          if (!_scanning && _receiptLocalPath != null) ...[
            const SizedBox(height: 16),
            _buildReceiptThumbnail(),
          ],

          const SizedBox(height: 24),
          _sectionLabel('or enter manually'),
          const SizedBox(height: 16),

          _label('Bill Title'),
          const SizedBox(height: 8),
          _textField(
            controller: _titleController,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 20),

          // ── Currency picker ─────────────────────────────────────────────────
          _label('Currency'),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: _loadingWallets ? null : _showCurrencyPicker,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.getCardColor(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.getDividerColor(context)),
              ),
              child: _loadingWallets
                  ? Row(children: [
                      const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.primaryPink)),
                      const SizedBox(width: 12),
                      Text('Loading wallets...',
                          style: TextStyle(
                              fontSize: 14,
                              color: AppColors.getTextSecondaryColor(context))),
                    ])
                  : Row(children: [
                      ClipOval(
                        child: Image.asset(
                          CurrencyData.getCurrencyFlag(_currency),
                          width: 32,
                          height: 32,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: 32,
                            height: 32,
                            color: AppColors.primaryPink.withOpacity(0.1),
                            child: const Icon(CupertinoIcons.flag,
                                color: AppColors.primaryPink, size: 16),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_currency,
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.getTextPrimaryColor(
                                          context))),
                              Text(CurrencyData.getCurrencyName(_currency),
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.getTextSecondaryColor(
                                          context))),
                            ]),
                      ),
                      Icon(CupertinoIcons.chevron_down,
                          size: 16,
                          color: AppColors.getTextSecondaryColor(context)),
                    ]),
            ),
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('Service Charge %'),
                    const SizedBox(height: 8),
                    _textField(
                      hint: '0',
                      keyboardType: TextInputType.number,
                      onChanged: (v) => setState(
                          () => _serviceChargePct = double.tryParse(v) ?? 0),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('Tax %'),
                    const SizedBox(height: 8),
                    _textField(
                      hint: '0',
                      keyboardType: TextInputType.number,
                      onChanged: (v) =>
                          setState(() => _taxPct = double.tryParse(v) ?? 0),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 32),
          _nextButton(
            label: 'Continue',
            enabled: _titleController.text.trim().length >= 2,
            onTap: () => setState(() => _step = 1),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptThumbnail() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.green.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              File(_receiptLocalPath!),
              width: 56,
              height: 56,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(CupertinoIcons.checkmark_circle_fill,
                      size: 14, color: Colors.green.shade600),
                  const SizedBox(width: 4),
                  Text('Receipt saved',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Colors.green.shade700)),
                ]),
                const SizedBox(height: 2),
                Text(
                    'Members can view the original receipt after bill is created.',
                    style: TextStyle(
                        fontSize: 11,
                        color: AppColors.getTextSecondaryColor(context))),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => setState(() {
              _receiptLocalPath = null;
              _receiptImageUrl = null;
            }),
            child: const Icon(CupertinoIcons.xmark_circle_fill,
                color: Colors.grey, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _scanButton(
      {required IconData icon,
      required String label,
      required VoidCallback onTap}) {
    return GestureDetector(
      onTap: _scanning ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.primaryPink.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primaryPink.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: AppColors.primaryPink, size: 24),
            const SizedBox(height: 4),
            Text(label,
                style: const TextStyle(
                    color: AppColors.primaryPink,
                    fontWeight: FontWeight.w600,
                    fontSize: 13)),
          ],
        ),
      ),
    );
  }

  // ── Step 1: Items ───────────────────────────────────────────────────────────

  Widget _buildItemsStep() {
    double subtotal = 0;
    for (final item in _items) {
      final price = double.tryParse(
              (item['priceController'] as TextEditingController).text) ??
          0;
      final qty =
          int.tryParse((item['qtyController'] as TextEditingController).text) ??
              1;
      subtotal += price * qty;
    }
    final scAmt = subtotal * (_serviceChargePct / 100);
    final taxAmt = (subtotal + scAmt) * (_taxPct / 100);
    final total = subtotal + scAmt + taxAmt;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (_receiptImageUrl != null) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.green.withOpacity(0.25)),
                  ),
                  child: Row(children: [
                    Icon(CupertinoIcons.photo,
                        size: 14, color: Colors.green.shade600),
                    const SizedBox(width: 6),
                    Text('Receipt attached — members can view it',
                        style: TextStyle(
                            fontSize: 11,
                            color: Colors.green.shade700,
                            fontWeight: FontWeight.w600)),
                  ]),
                ),
              ],
              ..._items
                  .asMap()
                  .entries
                  .map((entry) => _buildItemRow(entry.key, entry.value)),
              GestureDetector(
                onTap: _addItem,
                child: Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    border: Border.all(
                        color: AppColors.primaryPink.withOpacity(0.4)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(CupertinoIcons.add,
                          color: AppColors.primaryPink, size: 18),
                      SizedBox(width: 6),
                      Text('Add Item',
                          style: TextStyle(
                              color: AppColors.primaryPink,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: AppColors.getCardColor(context),
                    borderRadius: BorderRadius.circular(14),
                    border:
                        Border.all(color: AppColors.getDividerColor(context))),
                child: Column(
                  children: [
                    _summaryRow('Subtotal',
                        '${subtotal.toStringAsFixed(2)} $_currency'),
                    if (_serviceChargePct > 0)
                      _summaryRow(
                          'Service Charge (${_serviceChargePct.toStringAsFixed(0)}%)',
                          '${scAmt.toStringAsFixed(2)} $_currency'),
                    if (_taxPct > 0)
                      _summaryRow('Tax (${_taxPct.toStringAsFixed(0)}%)',
                          '${taxAmt.toStringAsFixed(2)} $_currency'),
                    const Divider(height: 16),
                    _summaryRow(
                        'Total', '${total.toStringAsFixed(2)} $_currency',
                        isBold: true),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: _nextButton(
            label: 'Continue',
            enabled: _items.isNotEmpty,
            onTap: () => setState(() => _step = 2),
          ),
        ),
      ],
    );
  }

  Widget _buildItemRow(int index, Map<String, dynamic> item) {
    final price = double.tryParse(
            (item['priceController'] as TextEditingController).text) ??
        0;
    final qty =
        int.tryParse((item['qtyController'] as TextEditingController).text) ??
            1;
    final unitPrice = qty > 1 ? price / qty : price;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: AppColors.getCardColor(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.getDividerColor(context))),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: TextField(
              controller: item['nameController'] as TextEditingController,
              style: TextStyle(
                  fontSize: 13, color: AppColors.getTextPrimaryColor(context)),
              decoration: InputDecoration(
                hintText: 'Item name',
                hintStyle:
                    TextStyle(color: AppColors.getTextSecondaryColor(context)),
                border: InputBorder.none,
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          SizedBox(
            width: 40,
            child: TextField(
              controller: item['qtyController'] as TextEditingController,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: '1',
                hintStyle:
                    TextStyle(color: AppColors.getTextSecondaryColor(context)),
                border: InputBorder.none,
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const Text('×', style: TextStyle(color: Colors.grey)),
          SizedBox(
            width: 64,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                TextField(
                  controller: item['priceController'] as TextEditingController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: '0.00',
                    hintStyle: TextStyle(
                        color: AppColors.getTextSecondaryColor(context)),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                if (qty > 1)
                  Text(
                    '${unitPrice.toStringAsFixed(2)} each',
                    style: TextStyle(
                        fontSize: 9,
                        color: AppColors.getTextSecondaryColor(context)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => _removeItem(index),
            child:
                const Icon(CupertinoIcons.delete, size: 18, color: Colors.red),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: isBold ? FontWeight.w800 : FontWeight.normal,
                  color: isBold
                      ? AppColors.getTextPrimaryColor(context)
                      : AppColors.getTextSecondaryColor(context))),
          Text(value,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
                  color: isBold
                      ? AppColors.primaryPink
                      : AppColors.getTextPrimaryColor(context))),
        ],
      ),
    );
  }

  // ── Step 2: Send To ─────────────────────────────────────────────────────────
  List<Map<String, dynamic>> _recentRecipients = [];
  bool _loadingRecent = true;
  final _dbSearchCtrl = TextEditingController();
  bool _dbSearching = false;
  String _dbSearchError = '';
  List<Map<String, dynamic>> _dbResults = [];
  bool _showDbPanel = false;

  Widget _buildSendStep() {
    final contactQuery = _searchController.text.toLowerCase();
    final availableContacts = _contacts
        .where((c) => !_invitedUsers.any((inv) => inv['id'] == c['id']))
        .where((c) {
      if (contactQuery.isEmpty) return true;
      final name = ((c['nickname'] as String? ?? '').isNotEmpty
              ? c['nickname']
              : c['username'] ?? '')
          .toLowerCase();
      final email = (c['email'] as String? ?? '').toLowerCase();
      final phone = (c['phone_number'] as String? ?? '').toLowerCase();
      return name.contains(contactQuery) ||
          email.contains(contactQuery) ||
          phone.contains(contactQuery);
    }).toList();

    final grouped = ContactsService.groupAlphabetically(availableContacts);
    final sortedKeys = grouped.keys.toList()..sort();

    final recentVisible = _recentRecipients
        .where((r) => !_invitedUsers.any((inv) => inv['id'] == r['id']))
        .take(5)
        .toList();

    return Column(children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          children: [
            // ── Invited chips ───────────────────────────────────────────────
            if (_invitedUsers.isNotEmpty) ...[
              Text('Sending to (${_invitedUsers.length})',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.getTextPrimaryColor(context))),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _invitedUsers.asMap().entries.map((e) {
                  final i = e.key;
                  final user = e.value;
                  final nick = (user['nickname'] as String? ?? '');
                  final name =
                      nick.isNotEmpty ? nick : (user['username'] ?? '');
                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primaryPink.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: AppColors.primaryPink.withOpacity(0.25)),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      CircleAvatar(
                        radius: 10,
                        backgroundColor: AppColors.primaryPink.withOpacity(0.2),
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : 'U',
                          style: const TextStyle(
                              fontSize: 9,
                              color: AppColors.primaryPink,
                              fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(name,
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryPink)),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => setState(() => _invitedUsers.removeAt(i)),
                        child: const Icon(CupertinoIcons.xmark,
                            size: 13, color: AppColors.primaryPink),
                      ),
                    ]),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: AppColors.getDividerColor(context)),
              const SizedBox(height: 12),
            ],

            // ── Contact filter search ───────────────────────────────────────
            Container(
              decoration: BoxDecoration(
                color: AppColors.getCardColor(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.getDividerColor(context)),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                style: TextStyle(color: AppColors.getTextPrimaryColor(context)),
                decoration: InputDecoration(
                  hintText: 'Search contacts...',
                  hintStyle: TextStyle(
                      color: AppColors.getTextSecondaryColor(context)
                          .withOpacity(0.6)),
                  border: InputBorder.none,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  prefixIcon: const Icon(CupertinoIcons.search,
                      color: AppColors.primaryPink, size: 18),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(CupertinoIcons.clear_thick_circled,
                              size: 16,
                              color: AppColors.getTextSecondaryColor(context)),
                          onPressed: () =>
                              setState(() => _searchController.clear()),
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 10),

            // ── Find by phone / email ───────────────────────────────────────
            GestureDetector(
              onTap: () => setState(() {
                _showDbPanel = !_showDbPanel;
                if (!_showDbPanel) {
                  _dbSearchCtrl.clear();
                  _dbResults = [];
                  _dbSearchError = '';
                }
              }),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: _showDbPanel
                      ? AppColors.primaryPink.withOpacity(0.08)
                      : AppColors.getCardColor(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _showDbPanel
                        ? AppColors.primaryPink.withOpacity(0.3)
                        : AppColors.getDividerColor(context),
                  ),
                ),
                child: Row(children: [
                  Icon(CupertinoIcons.person_badge_plus,
                      size: 16,
                      color: _showDbPanel
                          ? AppColors.primaryPink
                          : AppColors.getTextSecondaryColor(context)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Find by phone number or email',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: _showDbPanel
                            ? AppColors.primaryPink
                            : AppColors.getTextSecondaryColor(context),
                      ),
                    ),
                  ),
                  Icon(
                    _showDbPanel
                        ? CupertinoIcons.chevron_up
                        : CupertinoIcons.chevron_down,
                    size: 14,
                    color: AppColors.getTextSecondaryColor(context),
                  ),
                ]),
              ),
            ),

            if (_showDbPanel) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.getCardColor(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.getDividerColor(context)),
                ),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Enter a full phone number (e.g. +60123456789) or email',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppColors.getTextSecondaryColor(context)),
                      ),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(
                          child: TextField(
                            controller: _dbSearchCtrl,
                            keyboardType: TextInputType.emailAddress,
                            style: TextStyle(
                                fontSize: 14,
                                color: AppColors.getTextPrimaryColor(context)),
                            decoration: InputDecoration(
                              hintText: '+60123456789 or user@email.com',
                              hintStyle: TextStyle(
                                  color:
                                      AppColors.getTextSecondaryColor(context),
                                  fontSize: 13),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                      color:
                                          AppColors.getDividerColor(context))),
                              focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: const BorderSide(
                                      color: AppColors.primaryPink)),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              isDense: true,
                            ),
                            onSubmitted: (_) => _doDbSearch(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 42,
                          child: ElevatedButton(
                            onPressed: _dbSearching ? null : _doDbSearch,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryPink,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              elevation: 0,
                            ),
                            child: _dbSearching
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white))
                                : const Text('Search',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13)),
                          ),
                        ),
                      ]),
                      if (_dbSearchError.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(_dbSearchError,
                            style: TextStyle(
                                fontSize: 12,
                                color:
                                    AppColors.getTextSecondaryColor(context))),
                      ],
                      if (_dbResults.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        ..._dbResults
                            .map((u) => _buildUserTile(u, fromFind: true)),
                      ],
                    ]),
              ),
            ],

            const SizedBox(height: 20),

            // ── Recently ────────────────────────────────────────────────────
            if (!_loadingRecent && recentVisible.isNotEmpty) ...[
              _sectionLabel2('Recently'),
              const SizedBox(height: 4),
              ...recentVisible.map((r) => _buildUserTile(r)),
              const SizedBox(height: 12),
              Divider(height: 1, color: AppColors.getDividerColor(context)),
              const SizedBox(height: 12),
            ],

            // ── Contacts ─────────────────────────────────────────────────────
            if (_isLoadingContacts)
              const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child:
                      CircularProgressIndicator(color: AppColors.primaryPink),
                ),
              )
            else if (availableContacts.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Column(children: [
                    Icon(CupertinoIcons.person_3_fill,
                        size: 44,
                        color: AppColors.getTextSecondaryColor(context)
                            .withOpacity(0.3)),
                    const SizedBox(height: 12),
                    Text(
                      _searchController.text.isNotEmpty
                          ? 'No contacts matched'
                          : 'No contacts yet',
                      style: TextStyle(
                          fontSize: 14,
                          color: AppColors.getTextSecondaryColor(context)),
                    ),
                  ]),
                ),
              )
            else ...[
              _sectionLabel2('Contacts'),
              const SizedBox(height: 4),
              for (final letter in sortedKeys) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 2),
                  child: Text(letter,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                          color: AppColors.getTextSecondaryColor(context))),
                ),
                ...grouped[letter]!.map((c) => _buildUserTile(c)),
              ],
            ],

            const SizedBox(height: 100),
          ],
        ),
      ),

      // ── Bottom button ────────────────────────────────────────────────────
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(children: [
          if (_invitedUsers.isEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10)),
              child: Row(children: [
                Icon(CupertinoIcons.info_circle,
                    size: 16, color: Colors.orange.shade700),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                      'You can send to people later from the bill detail page.',
                      style: TextStyle(
                          fontSize: 12, color: Colors.orange.shade700)),
                ),
              ]),
            ),
          _nextButton(
            label: _creating ? 'Creating...' : 'Create Bill',
            enabled: !_creating,
            onTap: _createBill,
            isLast: true,
          ),
        ]),
      ),
    ]);
  }

// ── add this small helper (rename avoids conflict with existing _sectionLabel)
  Widget _sectionLabel2(String text) => Text(
        text,
        style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            color: AppColors.getTextSecondaryColor(context)),
      );

  Widget _buildUserTile(Map<String, dynamic> user, {bool fromFind = false}) {
    final username = user['username'] as String? ?? '';
    final nickname = user['nickname'] as String? ?? '';
    final displayName = nickname.isNotEmpty ? nickname : username;
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U';

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: AppColors.primaryPink.withOpacity(0.15),
        child: Text(initial,
            style: const TextStyle(
                color: AppColors.primaryPink, fontWeight: FontWeight.w800)),
      ),
      title: Text(displayName,
          style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.getTextPrimaryColor(context))),
      subtitle: Text(user['email'] ?? '',
          style: TextStyle(
              fontSize: 12, color: AppColors.getTextSecondaryColor(context))),
      trailing: const Icon(CupertinoIcons.add_circled_solid,
          color: AppColors.primaryPink),
      onTap: () {
        setState(() {
          _invitedUsers.add(user);
          if (fromFind) {
            _dbResults.remove(user);
          } else {
            _searchController.clear();
          }
        });
      },
    );
  } // ── Helpers ─────────────────────────────────────────────────────────────────

  Widget _label(String text) => Text(text,
      style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AppColors.getTextSecondaryColor(context)));

  Widget _sectionLabel(String text) => Row(children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(text,
              style: TextStyle(
                  color: AppColors.getTextSecondaryColor(context),
                  fontSize: 12)),
        ),
        const Expanded(child: Divider()),
      ]);

  Widget _textField({
    TextEditingController? controller,
    String? hint,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
          color: AppColors.getCardColor(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.getDividerColor(context))),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        style: TextStyle(color: AppColors.getTextPrimaryColor(context)),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
              color: AppColors.getTextSecondaryColor(context).withOpacity(0.6)),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
        onChanged: onChanged,
      ),
    );
  }

  Widget _nextButton({
    required String label,
    required bool enabled,
    required VoidCallback onTap,
    bool isLast = false,
  }) {
    return AnimatedOpacity(
      opacity: enabled ? 1.0 : 0.4,
      duration: const Duration(milliseconds: 200),
      child: Container(
        width: double.infinity,
        height: 54,
        decoration: BoxDecoration(
          gradient: isLast ? AppColors.primaryPinkGradient : null,
          color: isLast ? null : AppColors.primaryPink,
          borderRadius: BorderRadius.circular(16),
          boxShadow: enabled
              ? [
                  BoxShadow(
                      color: AppColors.primaryPink.withOpacity(0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 6))
                ]
              : [],
        ),
        child: TextButton(
          onPressed: enabled ? onTap : null,
          style: TextButton.styleFrom(
              backgroundColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16))),
          child: Text(label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Creator Item Selection Page
// ─────────────────────────────────────────────────────────────────────────────

class _CreatorItemSelectionPage extends StatefulWidget {
  final String billId;
  final int userId;
  final String billTitle;
  final String currency;
  final List<Map<String, dynamic>> items;
  final double serviceChargePct;
  final double taxPct;
  final int invitedCount;

  const _CreatorItemSelectionPage({
    required this.billId,
    required this.userId,
    required this.billTitle,
    required this.currency,
    required this.items,
    required this.serviceChargePct,
    required this.taxPct,
    required this.invitedCount,
  });

  @override
  State<_CreatorItemSelectionPage> createState() =>
      _CreatorItemSelectionPageState();
}

class _CreatorItemSelectionPageState extends State<_CreatorItemSelectionPage> {
  late Map<int, int> _mySelections;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _mySelections = {};
    for (int i = 0; i < widget.items.length; i++) {
      _mySelections[i] = 0; 
    }
  }

  double _unitPrice(int index) {
    final item = widget.items[index];
    final price = double.tryParse(item['price'].toString()) ?? 0;
    final qty = int.tryParse(item['quantity'].toString()) ?? 1;
    return qty > 1 ? price / qty : price;
  }

  double get _mySubtotal {
    double total = 0;
    for (int i = 0; i < widget.items.length; i++) {
      final qty = _mySelections[i] ?? 0;
      total += _unitPrice(i) * qty;
    }
    return total;
  }

  double get _myServiceCharge => _mySubtotal * (widget.serviceChargePct / 100);

  double get _myTax => (_mySubtotal + _myServiceCharge) * (widget.taxPct / 100);

  double get _myTotal => _mySubtotal + _myServiceCharge + _myTax;

  double get _grandTotal {
    double total = 0;
    for (int i = 0; i < widget.items.length; i++) {
      final item = widget.items[i];
      final price = double.tryParse(item['price'].toString()) ?? 0;
      final qty = int.tryParse(item['quantity'].toString()) ?? 1;
      total += price * qty;
    }
    final sc = total * (widget.serviceChargePct / 100);
    final tax = (total + sc) * (widget.taxPct / 100);
    return total + sc + tax;
  }

  double get _othersTotal => _grandTotal - _myTotal;

  Future<void> _saveAndFinish() async {
    setState(() => _saving = true);
    try {
      final detail =
          await ApiService.getSplitBillDetail(widget.billId, widget.userId);
      final serverItems =
          List<Map<String, dynamic>>.from(detail['items'] ?? []);

      final selections = <Map<String, dynamic>>[];
      for (int i = 0; i < serverItems.length && i < widget.items.length; i++) {
        final qty = _mySelections[i] ?? 0;
        if (qty > 0) {
          selections.add({
            'itemId': serverItems[i]['id'],
            'quantity': qty,
          });
        }
      }

      await ApiService.selectBillItems(
        billId: widget.billId,
        userId: widget.userId,
        selections: selections,
      );

      if (mounted) {
        // Show snack first, then double-pop back to SplitBillPage
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
            _othersTotal > 0
                ? widget.invitedCount == 1
                    ? 'Done! They owe you ${_othersTotal.toStringAsFixed(2)} ${widget.currency}'
                    : 'Done! Others owe you ${_othersTotal.toStringAsFixed(2)} ${widget.currency}'
                : 'Bill created! You paid for everything.',
          ),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ));
        // pop _CreatorItemSelectionPage then CreateBillPage
        Navigator.of(context)
          ..pop(true)
          ..pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red,
        ));
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: AppColors.getCardColor(context), shape: BoxShape.circle),
            child: Icon(CupertinoIcons.back,
                color: AppColors.getTextPrimaryColor(context)),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('What did you have?',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.getTextPrimaryColor(context))),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                        color: AppColors.primaryPink.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: AppColors.primaryPink.withOpacity(0.2))),
                    child: Row(
                      children: [
                        const Icon(CupertinoIcons.info_circle,
                            color: AppColors.primaryPink, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            widget.invitedCount == 1
                                ? 'Select what YOU had. The rest is what the other person owes you.'
                                : 'Select what YOU had. The rest will be split among others.',
                            style: TextStyle(
                                fontSize: 12,
                                color:
                                    AppColors.getTextSecondaryColor(context)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('${widget.billTitle} — Items',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.getTextSecondaryColor(context))),
                  const SizedBox(height: 12),
                  ...List.generate(widget.items.length, (i) {
                    final item = widget.items[i];
                    final totalQty =
                        int.tryParse(item['quantity'].toString()) ?? 1;
                    final unitPx = _unitPrice(i);
                    final myQty = _mySelections[i] ?? 0;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: myQty > 0
                            ? AppColors.primaryPink.withOpacity(0.06)
                            : AppColors.getCardColor(context),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: myQty > 0
                              ? AppColors.primaryPink.withOpacity(0.3)
                              : AppColors.getDividerColor(context),
                        ),
                      ),
                      child: Row(
                        children: [
                          if (totalQty == 1)
                            Checkbox(
                              value: myQty > 0,
                              onChanged: (v) => setState(
                                  () => _mySelections[i] = v == true ? 1 : 0),
                              activeColor: AppColors.primaryPink,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4)),
                            )
                          else
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                      CupertinoIcons.minus_circle_fill,
                                      size: 20,
                                      color: AppColors.primaryPink),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: myQty > 0
                                      ? () => setState(
                                          () => _mySelections[i] = myQty - 1)
                                      : null,
                                ),
                                SizedBox(
                                  width: 28,
                                  child: Text('$myQty',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700)),
                                ),
                                IconButton(
                                  icon: const Icon(
                                      CupertinoIcons.add_circled_solid,
                                      size: 20,
                                      color: AppColors.primaryPink),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: myQty < totalQty
                                      ? () => setState(
                                          () => _mySelections[i] = myQty + 1)
                                      : null,
                                ),
                              ],
                            ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item['name']?.toString() ?? '',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                        color: AppColors.getTextPrimaryColor(
                                            context))),
                                if (totalQty > 1)
                                  Text(
                                    '${unitPx.toStringAsFixed(2)} ${widget.currency} each · $totalQty pcs',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.getTextSecondaryColor(
                                            context)),
                                  ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                myQty > 0
                                    ? '${(unitPx * myQty).toStringAsFixed(2)} ${widget.currency}'
                                    : '${(unitPx * totalQty).toStringAsFixed(2)} ${widget.currency}',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: myQty > 0
                                        ? AppColors.primaryPink
                                        : AppColors.getTextSecondaryColor(
                                            context)),
                              ),
                              if (totalQty > 1 && myQty > 0)
                                Text(
                                  '$myQty × ${unitPx.toStringAsFixed(2)}',
                                  style: TextStyle(
                                      fontSize: 10,
                                      color: AppColors.getTextSecondaryColor(
                                          context)),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: AppColors.getCardColor(context),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: AppColors.getDividerColor(context))),
                    child: Column(
                      children: [
                        _row('Your subtotal',
                            '${_mySubtotal.toStringAsFixed(2)} ${widget.currency}'),
                        if (widget.serviceChargePct > 0)
                          _row(
                              'Your SC (${widget.serviceChargePct.toStringAsFixed(0)}%)',
                              '${_myServiceCharge.toStringAsFixed(2)} ${widget.currency}'),
                        if (widget.taxPct > 0)
                          _row(
                              'Your Tax (${widget.taxPct.toStringAsFixed(0)}%)',
                              '${_myTax.toStringAsFixed(2)} ${widget.currency}'),
                        const Divider(height: 16),
                        _row('Your total',
                            '${_myTotal.toStringAsFixed(2)} ${widget.currency}',
                            isBold: true),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                              color: Colors.green.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(8)),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                widget.invitedCount == 1
                                    ? 'They owe you'
                                    : 'Others owe you',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Colors.green.shade700),
                              ),
                              Text(
                                '${_othersTotal.toStringAsFixed(2)} ${widget.currency}',
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                    color: Colors.green.shade700),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: _saving ? null : _saveAndFinish,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryPink,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : const Text('Done',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool isBold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: isBold ? FontWeight.w800 : FontWeight.normal,
                    color: isBold
                        ? AppColors.getTextPrimaryColor(context)
                        : AppColors.getTextSecondaryColor(context))),
            Text(value,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
                    color: isBold
                        ? AppColors.primaryPink
                        : AppColors.getTextPrimaryColor(context))),
          ],
        ),
      );
}
