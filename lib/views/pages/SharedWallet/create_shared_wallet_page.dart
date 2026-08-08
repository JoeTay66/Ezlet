import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/contacts_service.dart'; // 引入 ContactsService

class CreateSharedWalletPage extends StatefulWidget {
  final int userId;
  const CreateSharedWalletPage({super.key, required this.userId});

  @override
  State<CreateSharedWalletPage> createState() => _CreateSharedWalletPageState();
}

class _CreateSharedWalletPageState extends State<CreateSharedWalletPage> {
  int _step = 0;
  String? _selectedCurrency;
  final _nameController = TextEditingController();
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _recentRecipients = [];
  bool _loadingRecent = true;
  final _dbSearchCtrl = TextEditingController();
  bool _dbSearching = false;
  String _dbSearchError = '';
  List<Map<String, dynamic>> _dbResults = [];
  bool _showDbPanel = false;

  int _dbTab = 0; // 0 = phone, 1 = email
  String _selectedDialCode = '+60';
  List<Map<String, dynamic>> _invitedUsers = [];
  List<Map<String, dynamic>> _contacts = [];

  bool _creating = false;
  bool _isLoadingContacts = true;

  static const _dialCodes = [
    {'country': 'Malaysia', 'code': '+60', 'currency': 'MYR'},
    {'country': 'Singapore', 'code': '+65', 'currency': 'SGD'},
    {'country': 'United States', 'code': '+1', 'currency': 'USD'},
    {'country': 'United Kingdom', 'code': '+44', 'currency': 'GBP'},
    {'country': 'Australia', 'code': '+61', 'currency': 'AUD'},
    {'country': 'Japan', 'code': '+81', 'currency': 'JPY'},
    {'country': 'Hong Kong', 'code': '+852', 'currency': 'HKD'},
    {'country': 'Thailand', 'code': '+66', 'currency': 'THB'},
    {'country': 'Canada', 'code': '+1', 'currency': 'CAD'},
  ];
  // Use currencies from CurrencyData
  final List<String> _currencies = CurrencyData.currencyData.keys.toList();

  @override
  void initState() {
    super.initState();
    _fetchContacts();
    _fetchRecentRecipients();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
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
    final raw = _dbSearchCtrl.text.trim();
    if (raw.isEmpty) return;

    // If phone tab, prepend dial code
    final query = _dbTab == 0 ? '$_selectedDialCode$raw' : raw;

    setState(() {
      _dbSearching = true;
      _dbSearchError = '';
      _dbResults = [];
    });
    try {
      final results = await ApiService.searchUsers(query);
      // NOTE: replace widget.userId with the correct userId field name for each page
      final filtered = results
          .where((u) =>
              u['id'] != widget.userId &&
              !_invitedUsers.any((inv) => inv['id'] == u['id']))
          .toList();
      if (mounted) {
        setState(() {
          _dbResults = filtered;
          _dbSearchError = filtered.isEmpty ? 'No user found' : '';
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

  // ── _showDialCodePicker ───────────────────────────────────────────────────────
  void _showDialCodePicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: AppColors.getSurfaceColor(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                color: AppColors.getDividerColor(context),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
              child: Text('Select country code',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.getTextPrimaryColor(context))),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: _dialCodes.length,
                separatorBuilder: (_, __) => Divider(
                    height: 1, color: AppColors.getDividerColor(context)),
                itemBuilder: (_, i) {
                  final d = _dialCodes[i];
                  final selected = d['code'] == _selectedDialCode;
                  return ListTile(
                    leading: ClipOval(
                      child: Image.asset(
                        CurrencyData.getCurrencyFlag(d['currency']!),
                        width: 32,
                        height: 32,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                            CupertinoIcons.flag,
                            size: 18,
                            color: AppColors.primaryPink),
                      ),
                    ),
                    title: Text(d['country']!,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.getTextPrimaryColor(context))),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(d['code']!,
                          style: TextStyle(
                              fontSize: 13,
                              color: AppColors.getTextSecondaryColor(context))),
                      if (selected) ...[
                        const SizedBox(width: 8),
                        const Icon(CupertinoIcons.checkmark_circle_fill,
                            color: AppColors.primaryPink, size: 18),
                      ],
                    ]),
                    onTap: () {
                      setState(() => _selectedDialCode = d['code']!);
                      Navigator.pop(ctx);
                    },
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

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
      if (mounted) {
        setState(() {
          _isLoadingContacts = false;
        });
      }
    }
  }

  Future<void> _createWallet() async {
    if (_selectedCurrency == null || _nameController.text.trim().isEmpty)
      return;
    setState(() => _creating = true);
    try {
      await ApiService.createSharedWallet(
        userId: widget.userId,
        name: _nameController.text.trim(),
        currencyCode: _selectedCurrency!,
        invitedUserIds: _invitedUsers.map((u) => u['id'] as int).toList(),
      );
      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Wallet created! Waiting for members to join.'),
          backgroundColor: AppColors.primaryPink,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Failed to create wallet. Try again.'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ));
      }
    } finally {
      if (mounted) setState(() => _creating = false);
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
          onPressed: () {
            if (_step > 0)
              setState(() => _step--);
            else
              Navigator.pop(context);
          },
        ),
        title: Text(
          ['Choose Currency', 'Name Your Wallet', 'Invite Members'][_step],
          style: TextStyle(
              fontSize: 20,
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
                      )),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _stepLabel('Currency', 0),
                _stepLabel('Name', 1),
                _stepLabel('Invite', 2),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: IndexedStack(
              index: _step,
              children: [
                _buildCurrencyStep(),
                _buildNameStep(),
                _buildInviteStep(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepLabel(String label, int i) {
    final isActive = i <= _step;
    return Text(label,
        style: TextStyle(
            fontSize: 12,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
            color: isActive
                ? AppColors.primaryPink
                : AppColors.getTextSecondaryColor(context)));
  }

  // ── STEP 0: CURRENCY ──────────────────────────────────────────────────────

  Widget _buildCurrencyStep() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
              'All transactions in this wallet will use the selected currency.',
              style: TextStyle(
                  fontSize: 14,
                  color: AppColors.getTextSecondaryColor(context))),
          const SizedBox(height: 24),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 2.4,
              ),
              itemCount: _currencies.length,
              itemBuilder: (context, i) {
                final code = _currencies[i];
                final name = CurrencyData.getCurrencyName(code);
                final flag = CurrencyData.getCurrencyFlag(code);
                final isSelected = _selectedCurrency == code;
                return GestureDetector(
                  onTap: () => setState(() => _selectedCurrency = code),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: isSelected
                          ? LinearGradient(colors: [
                              AppColors.primaryPink.withOpacity(0.15),
                              AppColors.darkPink.withOpacity(0.08),
                            ])
                          : null,
                      color:
                          isSelected ? null : AppColors.getCardColor(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: isSelected
                              ? AppColors.primaryPink
                              : AppColors.getDividerColor(context),
                          width: isSelected ? 1.5 : 1),
                    ),
                    child: Row(
                      children: [
                        ClipOval(
                          child: Image.asset(flag,
                              width: 28,
                              height: 28,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                        color: AppColors.primaryPink
                                            .withOpacity(0.2),
                                        shape: BoxShape.circle),
                                    child: Center(
                                        child: Text(code[0],
                                            style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700))),
                                  )),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(code,
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: isSelected
                                          ? AppColors.primaryPink
                                          : AppColors.getTextPrimaryColor(
                                              context))),
                              Text(name,
                                  style: TextStyle(
                                      fontSize: 10,
                                      color: AppColors.getTextSecondaryColor(
                                          context)),
                                  overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                        if (isSelected)
                          const Icon(CupertinoIcons.checkmark_circle_fill,
                              color: AppColors.primaryPink, size: 16),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          _buildNextButton(
              label: 'Continue',
              enabled: _selectedCurrency != null,
              onTap: () => setState(() => _step = 1)),
        ],
      ),
    );
  }

  // ── STEP 1: NAME ──────────────────────────────────────────────────────────

  Widget _buildNameStep() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Give your shared wallet a memorable name.',
              style: TextStyle(
                  fontSize: 14,
                  color: AppColors.getTextSecondaryColor(context))),
          const SizedBox(height: 32),
          if (_selectedCurrency != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                  color: AppColors.primaryPink.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipOval(
                    child: Image.asset(
                        CurrencyData.getCurrencyFlag(_selectedCurrency!),
                        width: 18,
                        height: 18,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            const Icon(Icons.flag, size: 16)),
                  ),
                  const SizedBox(width: 6),
                  Text('$_selectedCurrency Wallet',
                      style: const TextStyle(
                          color: AppColors.primaryPink,
                          fontWeight: FontWeight.w700,
                          fontSize: 13)),
                ],
              ),
            ),
          const SizedBox(height: 24),
          Container(
            decoration: BoxDecoration(
                color: AppColors.getCardColor(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.getDividerColor(context))),
            child: TextField(
              controller: _nameController,
              autofocus: true,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.getTextPrimaryColor(context)),
              decoration: InputDecoration(
                hintText: 'e.g. Family Trip, House Expenses...',
                hintStyle: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    color: AppColors.getTextSecondaryColor(context)
                        .withOpacity(0.6)),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.all(20),
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(left: 16, right: 8),
                  child: Icon(CupertinoIcons.creditcard,
                      color: AppColors.primaryPink),
                ),
                prefixIconConstraints: const BoxConstraints(),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const Spacer(),
          _buildNextButton(
              label: 'Continue',
              enabled: _nameController.text.trim().length >= 2,
              onTap: () => setState(() => _step = 2)),
        ],
      ),
    );
  }


  // ── STEP 2: INVITE ────────────────────────────────────────────────────────

  Widget _buildInviteStep() {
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
            Text('Invite at least 1 person. Wallet activates when they accept.',
                style: TextStyle(
                    fontSize: 14,
                    color: AppColors.getTextSecondaryColor(context))),
            const SizedBox(height: 16),

            // ── Invited chips ─────────────────────────────────────────────
            if (_invitedUsers.isNotEmpty) ...[
              Text('Invited (${_invitedUsers.length})',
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

            // ── Contact filter search ─────────────────────────────────────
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

            // ── Find by phone / email ─────────────────────────────────────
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
                        ..._dbResults.map((u) => _buildUserTile(u)),
                      ],
                    ]),
              ),
            ],

            const SizedBox(height: 20),

            // ── Recently ──────────────────────────────────────────────────
            if (!_loadingRecent && recentVisible.isNotEmpty) ...[
              _swSectionLabel('Recently'),
              const SizedBox(height: 4),
              ...recentVisible.map((r) => _buildUserTile(r)),
              const SizedBox(height: 12),
              Divider(height: 1, color: AppColors.getDividerColor(context)),
              const SizedBox(height: 12),
            ],

            // ── Contacts ──────────────────────────────────────────────────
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
              _swSectionLabel('Contacts'),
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

      // ── Bottom ──────────────────────────────────────────────────────────
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(children: [
          if (_invitedUsers.isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10)),
              child: Row(children: [
                Icon(CupertinoIcons.info_circle,
                    size: 16, color: Colors.orange.shade700),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                      'Wallet requires at least 1 other member to activate.',
                      style: TextStyle(
                          fontSize: 12, color: Colors.orange.shade700)),
                ),
              ]),
            ),
          _buildNextButton(
              label: _creating ? 'Creating...' : 'Create Wallet',
              enabled: _invitedUsers.isNotEmpty && !_creating,
              onTap: _createWallet,
              isLast: true),
        ]),
      ),
    ]);
  }

  Widget _swSectionLabel(String text) => Text(
        text,
        style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            color: AppColors.getTextSecondaryColor(context)),
      );

  Widget _buildUserTile(Map<String, dynamic> user) {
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
          _dbResults.remove(user);
          _searchController.clear();
        });
      },
    );
  }


  Widget _buildNextButton({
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
