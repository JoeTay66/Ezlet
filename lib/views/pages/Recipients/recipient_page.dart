import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/contacts_service.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';

// ── 国家代码数据 ──────────────────────────────────────────────────────────────
class _CountryCode {
  final String flag; // 图片路径
  final String name;
  final String dial;
  const _CountryCode(this.flag, this.name, this.dial);
}

const List<_CountryCode> _kCountryCodes = [
  _CountryCode('assets/imagesF/MsiaFlag.jpg', 'Malaysia', '+60'),
  _CountryCode('assets/imagesF/SgFlag.jpg', 'Singapore', '+65'),
  _CountryCode('assets/imagesF/UsFlag.png', 'United States', '+1'),
  _CountryCode('assets/imagesF/JapanFlag.jpg', 'Japan', '+81'),
  _CountryCode('assets/imagesF/HKFlag.jpg', 'Hong Kong', '+852'),
  _CountryCode('assets/imagesF/ThdFlag.webp', 'Thailand', '+66'),
  _CountryCode('assets/imagesF/AustraliaFlag.jpg', 'Australia', '+61'),
  _CountryCode('assets/imagesF/UKFlag.jpg', 'United Kingdom', '+44'),
  _CountryCode('assets/imagesF/CanadaFlag.jpg', 'Canada', '+1'),
];
// ═════════════════════════════════════════════════════════════════════════════
// RecipientsTabPage
// ═════════════════════════════════════════════════════════════════════════════

class RecipientsTabPage extends StatefulWidget {
  const RecipientsTabPage({super.key});

  @override
  State<RecipientsTabPage> createState() => _RecipientsTabPageState();
}

class _RecipientsTabPageState extends State<RecipientsTabPage> {
  final TextEditingController _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _contacts = [];
  List<Map<String, dynamic>> _recent = [];
  List<Map<String, dynamic>> _filtered = [];

  bool _loading = false;
  bool _searching = false;
  String _query = '';

  List<Map<String, dynamic>> _serverResults = [];
  String _serverError = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // ── 获取数据 ─────────────────────────────────────────────────────────────

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await Future.wait([
        ContactsService.getContacts(),
        ContactsService.getRecentRecipients(),
      ]);
      setState(() {
        _contacts = res[0];
        _recent = res[1];
        _filtered = _contacts;
        _loading = false;
      });
      if (_query.isNotEmpty) _onSearchChanged(_query);
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  // ── 搜索逻辑 ─────────────────────────────────────────────────────────────

  void _onSearchChanged(String q) {
    _query = q.trim();
    setState(() {
      _filtered = ContactsService.filterContacts(_contacts, _query);
      _serverResults = [];
      _serverError = '';
    });
    if (_query.length >= 3 && _filtered.isEmpty) {
      _serverSearch(_query);
    }
  }

  Future<void> _serverSearch(String q) async {
    setState(() => _searching = true);
    try {
      final session = await SecureStorageService.getUserSession();
      final myId = session?['userId'];
      final contactIds = _contacts.map((c) => c['id']).toSet();
      final results = await ApiService.searchUsers(q);
      setState(() {
        _serverResults = results
            .where((u) => u['id'] != myId && !contactIds.contains(u['id']))
            .toList();
        _searching = false;
        _serverError = _serverResults.isEmpty ? 'No user found' : '';
      });
    } catch (_) {
      setState(() {
        _searching = false;
        _serverError = 'Search failed. Try a complete phone or email.';
      });
    }
  }

  // ── 添加联系人 ───────────────────────────────────────────────────────────

  Future<void> _addContact(Map<String, dynamic> user) async {
    try {
      await ContactsService.addContact(user['id'] as int);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${user['username']} added to contacts'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // ── 移除联系人 ────────────────────────────────────────────────────────────

  Future<void> _removeContact(Map<String, dynamic> contact) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.getSurfaceColor(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Remove contact',
            style: TextStyle(
                color: AppColors.getTextPrimaryColor(context),
                fontWeight: FontWeight.bold)),
        content: Text(
          'Remove ${contact['nickname'] ?? contact['username']} from your contacts?',
          style: TextStyle(color: AppColors.getTextSecondaryColor(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel',
                style:
                    TextStyle(color: AppColors.getTextSecondaryColor(context))),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove',
                style: TextStyle(
                    color: AppColors.warningRed, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await ContactsService.removeContact(contact['id'] as int);
    await _load();
  }

  // ── 修改昵称 ─────────────────────────────────────────────────────────

  Future<void> _editNickname(Map<String, dynamic> contact) async {
    final ctrl = TextEditingController(text: contact['nickname'] ?? '');
    final username = contact['username'] as String? ?? '';

    final result = await showDialog<String>(
      context: context,
      barrierColor: Colors.black54,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.getSurfaceColor(context),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.18),
                blurRadius: 32,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryPinkGradient,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: Colors.white24,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                          CupertinoIcons.pencil_ellipsis_rectangle,
                          color: Colors.white,
                          size: 24),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Set Nickname',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '@$username',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nickname (optional)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.getTextSecondaryColor(context),
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest
                            .withOpacity(0.4),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: TextField(
                        controller: ctrl,
                        autofocus: true,
                        style: TextStyle(
                          color: AppColors.getTextPrimaryColor(context),
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: InputDecoration(
                          hintText: 'e.g. Mum, Best Friend…',
                          hintStyle: TextStyle(
                            color: AppColors.getTextSecondaryColor(context),
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                          ),
                          prefixIcon: Icon(CupertinoIcons.person_crop_circle,
                              color: AppColors.primaryPink, size: 20),
                          suffixIcon: IconButton(
                            // ✅ 修复：防止Material Icon乱码，换成Cupertino的清除图标
                            icon: Icon(CupertinoIcons.clear_thick_circled,
                                color: AppColors.getTextSecondaryColor(context)
                                    .withOpacity(0.6),
                                size: 18),
                            onPressed: () => ctrl.clear(),
                          ),
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'This name is only visible to you.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.getTextSecondaryColor(context),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                                color: AppColors.getDividerColor(context)),
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: TextStyle(
                            color: AppColors.getTextSecondaryColor(context),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      // ✅ 修复：移除了默认 padding，让渐变色完美填充按钮
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, ctrl.text),
                        style: ElevatedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ).copyWith(
                          elevation: WidgetStateProperty.all(0),
                        ),
                        child: Ink(
                          decoration: BoxDecoration(
                            gradient: AppColors.primaryPinkGradient,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            alignment: Alignment.center,
                            child: const Text(
                              'Save',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (result == null) return;
    await ContactsService.updateNickname(contact['id'] as int, result);
    await _load();
  }

  // ── 联系人详情 BottomSheet ────────────────────────────────────────────────

  void _showContactDetail(Map<String, dynamic> contact) {
    final username = contact['username'] as String? ?? '';
    final nickname = contact['nickname'] as String?;
    final displayName = (nickname?.isNotEmpty == true) ? nickname! : username;
    final initial = displayName[0].toUpperCase();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (ctx) => GestureDetector(
        onTap: () => Navigator.pop(ctx),
        behavior: HitTestBehavior.opaque,
        child: Container(
          color: Colors.transparent,
          child: GestureDetector(
            onTap: () {},
            child: DraggableScrollableSheet(
              initialChildSize: 0.55,
              minChildSize: 0.4,
              maxChildSize: 0.85,
              builder: (_, scrollCtrl) => Container(
                decoration: BoxDecoration(
                  color: AppColors.getSurfaceColor(context),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(32)),
                ),
                child: ListView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
                  children: [
                    Center(
                      child: Container(
                        width: 48,
                        height: 5,
                        margin: const EdgeInsets.only(bottom: 24),
                        decoration: BoxDecoration(
                          color: AppColors.getDividerColor(context)
                              .withOpacity(0.5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    Center(
                      child: Column(
                        children: [
                          Container(
                            width: 88,
                            height: 88,
                            decoration: BoxDecoration(
                              gradient: AppColors.primaryPinkGradient,
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: AppColors.getSurfaceColor(context),
                                  width: 4),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primaryPink.withOpacity(0.3),
                                  blurRadius: 16,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Center(
                              child: Text(initial,
                                  style: const TextStyle(
                                      fontSize: 36,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white)),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(displayName,
                              style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      AppColors.getTextPrimaryColor(context))),
                          if (nickname?.isNotEmpty == true) ...[
                            const SizedBox(height: 4),
                            Text('@$username',
                                style: TextStyle(
                                    fontSize: 14,
                                    color: AppColors.getTextSecondaryColor(
                                        context))),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest
                            .withOpacity(0.3),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        children: [
                          _detailRow(CupertinoIcons.envelope_fill, 'Email',
                              contact['email'] ?? '—'),
                          const Divider(height: 24, thickness: 1),
                          _detailRow(CupertinoIcons.phone_fill, 'Phone',
                              contact['phone_number'] ?? '—'),
                          const Divider(height: 24, thickness: 1),
                          _detailRow(CupertinoIcons.globe, 'Country',
                              contact['country'] ?? '—'),
                          if (contact['added_at'] != null) ...[
                            const Divider(height: 24, thickness: 1),
                            _detailRow(CupertinoIcons.calendar, 'Added',
                                _formatDate(contact['added_at'])),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: _actionBtn(
                            icon: CupertinoIcons.pencil,
                            label: 'Nickname',
                            onTap: () {
                              Navigator.pop(ctx);
                              _editNickname(contact);
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _actionBtn(
                            icon: CupertinoIcons.trash,
                            label: 'Remove',
                            color: AppColors.warningRed,
                            onTap: () {
                              Navigator.pop(ctx);
                              _removeContact(contact);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primaryPink.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 18, color: AppColors.primaryPink),
        ),
        const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.getTextSecondaryColor(context))),
            const SizedBox(height: 2),
            Text(value,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.getTextPrimaryColor(context))),
          ],
        ),
      ],
    );
  }

  Widget _actionBtn({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? color,
  }) {
    final c = color ?? AppColors.primaryPink;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: c.withOpacity(0.08),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            Icon(icon, color: c, size: 24),
            const SizedBox(height: 6),
            Text(label,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: c)),
          ],
        ),
      ),
    );
  }

  String _formatDate(String? raw) {
    if (raw == null) return '—';
    try {
      final d = DateTime.parse(raw);
      return '${d.day}/${d.month}/${d.year}';
    } catch (_) {
      return raw;
    }
  }

  // ── BUILD ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Recipients',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: AppColors.getTextPrimaryColor(context),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _showAddContactSheet,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                          gradient: AppColors.primaryPinkGradient,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primaryPink.withOpacity(0.3),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            )
                          ]),
                      child: const Icon(CupertinoIcons.person_add,
                          color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),

            // Search bar
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              child: Container(
                height: 50,
                decoration: BoxDecoration(
                    color: AppColors.getCardColor(context),
                    borderRadius: BorderRadius.circular(25),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      )
                    ]),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: _onSearchChanged,
                  style: TextStyle(
                      color: AppColors.getTextPrimaryColor(context),
                      fontSize: 15),
                  decoration: InputDecoration(
                    hintText: 'Search contacts...',
                    hintStyle: TextStyle(
                        color: AppColors.getTextSecondaryColor(context),
                        fontSize: 15),
                    prefixIcon: Icon(
                      CupertinoIcons.search,
                      color: _query.isNotEmpty
                          ? AppColors.primaryPink
                          : AppColors.getTextSecondaryColor(context),
                      size: 20,
                    ),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: Icon(CupertinoIcons.clear_thick_circled,
                                color: AppColors.getTextSecondaryColor(context)
                                    .withOpacity(0.6),
                                size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              _onSearchChanged('');
                            },
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                ),
              ),
            ),

            // Body
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.primaryPink))
                  : _buildBody(),
            ),
          ],
        ),
      ),
    );
  }

  // ── Body ─────────────────────────────────────────────────────────────────

  Widget _buildBody() {
    if (_query.isNotEmpty) return _buildSearchView();

    return RefreshIndicator(
      color: AppColors.primaryPink,
      onRefresh: _load,
      child: CustomScrollView(
        slivers: [
          if (_recent.isNotEmpty) ...[
            _sliverHeader('Recent'),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 100,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: _recent.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 16),
                  itemBuilder: (_, i) => _recentChip(_recent[i]),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 8)),
          ],
          if (_contacts.isEmpty)
            SliverFillRemaining(child: _emptyState())
          else
            ..._buildAlphaSliver(),
        ],
      ),
    );
  }

  // ── Search view ───────────────────────────────────────────────────────────

  Widget _buildSearchView() {
    final hasLocal = _filtered.isNotEmpty;
    final hasServer = _serverResults.isNotEmpty;

    if (!hasLocal && !hasServer && !_searching && _serverError.isEmpty) {
      return Center(
        child: Text('Type more to search...',
            style: TextStyle(
                color: AppColors.getTextSecondaryColor(context),
                fontWeight: FontWeight.w500)),
      );
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      children: [
        if (hasLocal) ...[
          ...(_filtered.map((c) => _contactTile(c, isContact: true))),
        ],
        if (_searching)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: AppColors.primaryPink),
                ),
                const SizedBox(width: 12),
                Text('Searching...',
                    style: TextStyle(
                        color: AppColors.getTextSecondaryColor(context),
                        fontWeight: FontWeight.w600)),
              ],
            ),
          )
        else if (hasServer) ...[
          _sectionLabel('Other Users'),
          ..._serverResults.map((u) => _contactTile(u, isContact: false)),
        ] else if (_serverError.isNotEmpty && !hasLocal) ...[
          const SizedBox(height: 48),
          Center(
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.primaryPink.withOpacity(0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(CupertinoIcons.search_circle_fill,
                      size: 56, color: AppColors.primaryPink.withOpacity(0.6)),
                ),
                const SizedBox(height: 16),
                Text(_serverError,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: AppColors.getTextPrimaryColor(context),
                        fontSize: 16,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Text(
                  'Enter a complete phone number or email\nto find users not in your contacts.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 13,
                      color: AppColors.getTextSecondaryColor(context)),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ── Alpha sliver list ─────────────────────────────────────────────────────

  List<Widget> _buildAlphaSliver() {
    final groups = ContactsService.groupAlphabetically(_contacts);
    final slivers = <Widget>[];
    for (final entry in groups.entries) {
      // ✅ 标题不再需要额外用 Padding 包装，内部已经定义好边距
      slivers.add(SliverToBoxAdapter(child: _sectionLabel(entry.key)));
      slivers.add(
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (_, i) => _contactTile(entry.value[i], isContact: true),
              childCount: entry.value.length,
            ),
          ),
        ),
      );
    }
    return slivers;
  }

  // ── Widgets ───────────────────────────────────────────────────────────────

  Widget _sliverHeader(String title) =>
      SliverToBoxAdapter(child: _sectionLabel(title));

  // ✅ 修复：直接在这个基础 Widget 里添加水平方向的 24px Padding，保证全屏左右对齐
  Widget _sectionLabel(String label) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.primaryPink,
            letterSpacing: 0.5,
          ),
        ),
      );

  Widget _recentChip(Map<String, dynamic> user) {
    final name = user['username'] as String? ?? '';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
        _showContactDetail(user);
      },
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
                gradient: AppColors.primaryPinkGradient,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryPink.withOpacity(0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  )
                ]),
            child: Center(
              child: Text(initial,
                  style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: 64,
            child: Text(
              name,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.getTextPrimaryColor(context)),
            ),
          ),
        ],
      ),
    );
  }

  // ── Contact tile (含向左滑删除 Dismissible) ───────────────────────────────

  Widget _contactTile(Map<String, dynamic> user, {required bool isContact}) {
    final username = user['username'] as String? ?? '';
    final nickname = user['nickname'] as String?;
    final displayName = (nickname?.isNotEmpty == true) ? nickname! : username;
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : '?';
    final email = user['email'] as String? ?? '';
    final country = user['country'] as String? ?? '';

    // 卡片本身 UI
    final Widget card = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              gradient: isContact
                  ? AppColors.primaryPinkGradient
                  : const LinearGradient(
                      colors: [Color(0xFFBDBDBD), Color(0xFF9E9E9E)]),
              shape: BoxShape.circle,
              border:
                  Border.all(color: AppColors.getCardColor(context), width: 2),
            ),
            child: Center(
              child: Text(initial,
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(displayName,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.getTextPrimaryColor(context))),
                    ),
                    if (nickname?.isNotEmpty == true) ...[
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text('@$username',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.getTextSecondaryColor(context)
                                    .withOpacity(0.8))),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(email,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.getTextSecondaryColor(context))),
                if (country.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: Text(country,
                        style: TextStyle(
                            fontSize: 12,
                            color: AppColors.getTextSecondaryColor(context)
                                .withOpacity(0.7))),
                  ),
              ],
            ),
          ),
          if (isContact)
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest
                    .withOpacity(0.4),
                shape: BoxShape.circle,
              ),
              child: Icon(CupertinoIcons.chevron_right,
                  size: 14, color: AppColors.getTextSecondaryColor(context)),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              decoration: BoxDecoration(
                  gradient: AppColors.primaryPinkGradient,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryPink.withOpacity(0.3),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    )
                  ]),
              child: const Text('Add',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w800)),
            ),
        ],
      ),
    );

    // 交互内容包装
    Widget content = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => isContact ? _showContactDetail(user) : _showAddConfirm(user),
      child: card,
    );

    // ✅ 修复：如果是联系人，则添加 Dismissible 支持向左滑删除
    if (isContact) {
      content = Dismissible(
        key: ValueKey('contact_dismiss_${user['id']}'),
        direction: DismissDirection.endToStart, // 限制只能从右向左滑
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          decoration: BoxDecoration(
            color: AppColors.warningRed,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(CupertinoIcons.trash_fill, color: Colors.white, size: 24),
              SizedBox(height: 4),
              Text('Delete',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        confirmDismiss: (_) async {
          return await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: AppColors.getSurfaceColor(context),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              title: Text('Remove contact',
                  style: TextStyle(
                      color: AppColors.getTextPrimaryColor(context),
                      fontWeight: FontWeight.bold)),
              content: Text(
                'Remove $displayName from your contacts?',
                style:
                    TextStyle(color: AppColors.getTextSecondaryColor(context)),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text('Cancel',
                      style: TextStyle(
                          color: AppColors.getTextSecondaryColor(context))),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Remove',
                      style: TextStyle(
                          color: AppColors.warningRed,
                          fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          );
        },
        onDismissed: (_) {
          // 同步移除本地列表数据，防止报错
          setState(() {
            _contacts.removeWhere((c) => c['id'] == user['id']);
            _filtered.removeWhere((c) => c['id'] == user['id']);
            _recent.removeWhere((c) => c['id'] == user['id']);
          });
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('$displayName removed'),
                backgroundColor: AppColors.warningRed,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            );
          }
          // 异步调后台
          ContactsService.removeContact(user['id'] as int).then((_) {
            _load();
          }).catchError((e) => debugPrint(e.toString()));
        },
        child: content,
      );
    }

    // 保持卡片之间的间距（Margin需要放在 Dismissible 外部，防止红色背景越界）
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: content,
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: AppColors.primaryPink.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(CupertinoIcons.person_3_fill,
                size: 48, color: AppColors.primaryPink.withOpacity(0.6)),
          ),
          const SizedBox(height: 24),
          Text('No contacts yet',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.getTextPrimaryColor(context))),
          const SizedBox(height: 10),
          Text(
            'Tap the + button to add someone,\nor search by phone / email.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: AppColors.getTextSecondaryColor(context)),
          ),
        ],
      ),
    );
  }

  // ── Add Contact Sheet ──────────────────────────────────────────────────────

  void _showAddContactSheet() {
    _CountryCode selectedCountry = _kCountryCodes[0];
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();

    bool searching = false;
    String error = '';
    Map<String, dynamic>? resultUser;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          Future<void> handleSearch(bool isPhone) async {
            FocusScope.of(ctx).unfocus();
            String query = '';
            if (isPhone) {
              if (phoneCtrl.text.trim().length < 6) {
                setS(() => error = 'Please enter a valid local phone number');
                return;
              }
              query = '${selectedCountry.dial}${phoneCtrl.text.trim()}';
            } else {
              if (!emailCtrl.text.contains('@')) {
                setS(() => error = 'Please enter a valid email address');
                return;
              }
              query = emailCtrl.text.trim();
            }

            setS(() {
              searching = true;
              error = '';
              resultUser = null;
            });

            try {
              final session = await SecureStorageService.getUserSession();
              final myId = session?['userId'];
              final contactIds = _contacts.map((c) => c['id']).toSet();
              final found = await ApiService.searchUsers(query);

              final exactMatches = found.where((u) {
                if (u['id'] == myId || contactIds.contains(u['id']))
                  return false;
                if (isPhone) {
                  return u['phone_number'] == query;
                } else {
                  return (u['email'] as String).toLowerCase() ==
                      query.toLowerCase();
                }
              }).toList();

              setS(() {
                searching = false;
                if (exactMatches.isNotEmpty) {
                  resultUser = exactMatches.first;
                } else {
                  error =
                      'No user found. Please check the ${isPhone ? "phone number" : "email"} and try again.';
                }
              });
            } catch (_) {
              setS(() {
                searching = false;
                error = 'Search failed. Please try again.';
              });
            }
          }

          void pickCountry() {
            showModalBottomSheet(
              context: ctx,
              backgroundColor: AppColors.getSurfaceColor(context),
              shape: const RoundedRectangleBorder(
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(32))),
              builder: (innerCtx) => Container(
                padding: const EdgeInsets.only(top: 12),
                height: MediaQuery.of(innerCtx).size.height * 0.5,
                child: Column(
                  children: [
                    Container(
                      width: 48,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color:
                            AppColors.getDividerColor(context).withOpacity(0.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: _kCountryCodes.length,
                        itemBuilder: (_, i) {
                          final cc = _kCountryCodes[i];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 32, vertical: 4),
                            leading: ClipOval(
                              child: Image.asset(
                                cc.flag,
                                width: 36,
                                height: 36,
                                fit: BoxFit.cover,
                              ),
                            ),
                            title: Text(cc.name,
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.getTextPrimaryColor(
                                        context))),
                            trailing: Text(cc.dial,
                                style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.getTextSecondaryColor(
                                        context))),
                            onTap: () {
                              setS(() {
                                selectedCountry = cc;
                                resultUser = null;
                                error = '';
                              });
                              Navigator.pop(innerCtx);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          // 封装好的组件：消除 Search 按钮和结果显示的重复代码
          Widget _buildSearchActionAndResult(bool isPhone) {
            return Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: searching ? null : () => handleSearch(isPhone),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryPink,
                      disabledBackgroundColor:
                          Theme.of(context).colorScheme.surfaceContainerHighest,
                      foregroundColor: Colors.white,
                      disabledForegroundColor: Colors.white70,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: searching
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2.5))
                        : const Text('Find User',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 32),
                if (resultUser != null)
                  _contactTile(resultUser!, isContact: false)
                else if (error.isNotEmpty)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(error,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: AppColors.warningRed,
                              fontWeight: FontWeight.w500,
                              fontSize: 14)),
                    ),
                  ),
              ],
            );
          }

          return Container(
            height: MediaQuery.of(context).size.height * 0.88,
            padding:
                EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            decoration: BoxDecoration(
              color: AppColors.getSurfaceColor(context),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(32)),
            ),
            child: DefaultTabController(
              length: 2,
              child: Column(
                children: [
                  // Drag Handle
                  Container(
                    width: 48,
                    height: 5,
                    margin: const EdgeInsets.only(top: 12, bottom: 20),
                    decoration: BoxDecoration(
                      color:
                          AppColors.getDividerColor(context).withOpacity(0.5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),

                  // Header Title
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Add New Contact',
                          style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: AppColors.getTextPrimaryColor(context))),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Modern Tab Bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Container(
                      height: 46,
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest
                            .withOpacity(0.4),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: TabBar(
                        indicator: BoxDecoration(
                            color: AppColors.getCardColor(context),
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.06),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              )
                            ]),
                        indicatorSize: TabBarIndicatorSize.tab,
                        dividerColor: Colors.transparent,
                        labelColor: AppColors.primaryPink,
                        unselectedLabelColor:
                            AppColors.getTextSecondaryColor(context),
                        labelStyle: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700),
                        unselectedLabelStyle: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600),
                        onTap: (_) =>
                            setS(() => {error = '', resultUser = null}),
                        tabs: const [
                          Tab(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(CupertinoIcons.device_phone_portrait,
                                    size: 18),
                                SizedBox(width: 8),
                                Text('Phone'),
                              ],
                            ),
                          ),
                          Tab(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(CupertinoIcons.mail, size: 18),
                                SizedBox(width: 8),
                                Text('Email'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Contents
                  Expanded(
                    child: TabBarView(
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        // ── Tab 1: Phone ──
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                GestureDetector(
                                  onTap: pickCountry,
                                  child: Container(
                                    height: 56,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .surfaceContainerHighest
                                          .withOpacity(0.3),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Row(
                                      children: [
                                        ClipOval(
                                          child: Image.asset(
                                            selectedCountry.flag,
                                            width: 28,
                                            height: 28,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(selectedCountry.dial,
                                            style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors
                                                    .getTextPrimaryColor(
                                                        context))),
                                        const SizedBox(width: 6),
                                        Icon(CupertinoIcons.chevron_down,
                                            size: 14,
                                            color:
                                                AppColors.getTextSecondaryColor(
                                                    context)),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Container(
                                    height: 56,
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .surfaceContainerHighest
                                          .withOpacity(0.3),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: TextField(
                                      controller: phoneCtrl,
                                      keyboardType: TextInputType.phone,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.allow(
                                            RegExp(r'[\d\s\-]'))
                                      ],
                                      style: TextStyle(
                                          color: AppColors.getTextPrimaryColor(
                                              context),
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600),
                                      decoration: InputDecoration(
                                        hintText: 'Phone number',
                                        hintStyle: TextStyle(
                                            color:
                                                AppColors.getTextSecondaryColor(
                                                        context)
                                                    .withOpacity(0.6),
                                            fontSize: 15,
                                            fontWeight: FontWeight.w500),
                                        border: InputBorder.none,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                                horizontal: 16, vertical: 18),
                                      ),
                                    ),
                                  ),
                                ),
                              ]),
                              const SizedBox(height: 24),
                              _buildSearchActionAndResult(true),
                            ],
                          ),
                        ),

                        // ── Tab 2: Email ──
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                height: 56,
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest
                                      .withOpacity(0.3),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: TextField(
                                  controller: emailCtrl,
                                  keyboardType: TextInputType.emailAddress,
                                  style: TextStyle(
                                      color: AppColors.getTextPrimaryColor(
                                          context),
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600),
                                  decoration: InputDecoration(
                                    hintText: 'Email address',
                                    hintStyle: TextStyle(
                                        color: AppColors.getTextSecondaryColor(
                                                context)
                                            .withOpacity(0.6),
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500),
                                    prefixIcon: Icon(CupertinoIcons.mail_solid,
                                        color: AppColors.getTextSecondaryColor(
                                                context)
                                            .withOpacity(0.6),
                                        size: 20),
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 18),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),
                              _buildSearchActionAndResult(false),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ── 确认添加联系人 ────────────────────────────────────────────────────────

  void _showAddConfirm(Map<String, dynamic> user) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.getSurfaceColor(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Add Contact',
            style: TextStyle(
                color: AppColors.getTextPrimaryColor(context),
                fontWeight: FontWeight.bold)),
        content: Text(
          'Add ${user['username']} to your contacts?',
          style: TextStyle(color: AppColors.getTextSecondaryColor(context)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel',
                  style: TextStyle(
                      color: AppColors.getTextSecondaryColor(context)))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryPink,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12))),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
              _addContact(user);
            },
            child: const Text('Add',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
