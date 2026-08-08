import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/views/pages/SharedWallet/create_shared_wallet_page.dart';
import 'package:fyptest1/views/pages/SharedWallet/shared_wallet_detail_page.dart';

class SharedWalletPage extends StatefulWidget {
  const SharedWalletPage({super.key});

  @override
  State<SharedWalletPage> createState() => SharedWalletPageState();
}

class SharedWalletPageState extends State<SharedWalletPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int? _userId;

  List<Map<String, dynamic>> _myWallets = [];
  List<Map<String, dynamic>> _invitations = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> loadData() async {
    setState(() => _loading = true);
    try {
      final session = await SecureStorageService.getUserSession();
      if (session == null) return;
      _userId = session['userId'] as int;

      final wallets = await ApiService.getSharedWallets(_userId!);
      final invitations = await ApiService.getSharedWalletInvitations(_userId!);

      if (mounted) {
        setState(() {
          _myWallets = wallets
              .where(
                  (w) => w['role'] == 'owner' || w['member_status'] == 'active')
              .toList();
          _invitations = invitations;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading shared wallets: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _respondInvitation(String walletId, String action) async {
    try {
      await ApiService.respondSharedWalletInvitation(
          walletId: walletId, userId: _userId!, action: action);
      await loadData();
      if (mounted) {
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Row(children: [
            Icon(
              action == 'accept'
                  ? CupertinoIcons.checkmark_circle_fill
                  : CupertinoIcons.xmark_circle_fill,
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: 8),
            Text(action == 'accept'
                ? 'Successfully joined the wallet!'
                : 'Invitation declined'),
          ]),
          backgroundColor:
              action == 'accept' ? AppColors.primaryPink : Colors.grey[700],
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(16),
        ));
      }
    } catch (e) {
      debugPrint('Respond invitation error: $e');
    }
  }

  static const List<List<Color>> _palettes = [
    [Color(0xFFFF6B9D), Color(0xFFD6336C)],
    [Color(0xFF667EEA), Color(0xFF764BA2)],
    [Color(0xFF11998E), Color(0xFF38EF7D)],
    [Color(0xFFF093FB), Color(0xFFF5576C)],
    [Color(0xFF4FACFE), Color(0xFF00F2FE)],
    [Color(0xFFFA709A), Color(0xFFFEE140)],
    [Color(0xFF43E97B), Color(0xFF38F9D7)],
    [Color(0xFFFDA085), Color(0xFFF6D365)],
  ];

  List<Color> _paletteFor(String name) =>
      _palettes[name.hashCode.abs() % _palettes.length];

  @override
  Widget build(BuildContext context) {
    final pendingCount = _invitations.length;

    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Shared Wallets',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.getTextPrimaryColor(context),
          ),
        ),
        actions: [
          GestureDetector(
            onTap: () async {
              HapticFeedback.lightImpact();
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        CreateSharedWalletPage(userId: _userId ?? 0)),
              );
              if (result == true) loadData();
            },
            child: Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                gradient: AppColors.primaryPinkGradient,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryPink.withOpacity(0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.add, color: Colors.white, size: 15),
                  SizedBox(width: 5),
                  Text('New',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13)),
                ],
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: TabBar(
            controller: _tabController,
            indicatorColor: AppColors.primaryPink,
            indicatorWeight: 2.5,
            labelColor: AppColors.primaryPink,
            unselectedLabelColor: AppColors.getTextSecondaryColor(context),
            labelStyle:
                const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            tabs: [
              const Tab(text: 'My Wallets'),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Invitations'),
                    if (pendingCount > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primaryPink,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text('$pendingCount',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800)),
                      ),
                    ]
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryPink))
          : TabBarView(
              controller: _tabController,
              children: [_buildMyWallets(), _buildInvitations()],
            ),
    );
  }

  // ── MY WALLETS ────────────────────────────────────────────────────────────

  Widget _buildMyWallets() {
    if (_myWallets.isEmpty) {
      return _buildEmpty(
        icon: CupertinoIcons.creditcard,
        title: 'No shared wallets yet',
        subtitle:
            'Pool money with friends or family.\nCreate one to get started.',
        buttonLabel: 'Create Wallet',
        onTap: () async {
          HapticFeedback.lightImpact();
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => CreateSharedWalletPage(userId: _userId ?? 0)),
          );
          if (result == true) loadData();
        },
      );
    }

    return RefreshIndicator(
      color: AppColors.primaryPink,
      onRefresh: loadData,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
        itemCount: _myWallets.length,
        itemBuilder: (context, i) => _buildWalletCard(_myWallets[i]),
      ),
    );
  }

  // ── CREDIT-CARD SHAPED WALLET ─────────────────────────────────────────────

  Widget _buildWalletCard(Map<String, dynamic> wallet) {
    final status = wallet['status'] ?? 'pending';
    final isActive = status == 'active';
    final isClosing = status == 'closing';
    final isPending = status == 'pending';

    final balance = double.tryParse(wallet['balance'].toString()) ?? 0.0;
    final activeMembers = wallet['active_member_count'] ?? 0;
    final totalMembers = wallet['total_member_count'] ?? 0;
    final isOwner = wallet['role'] == 'owner';
    final currencyCode = wallet['currency_code'] ?? '';
    final walletName = wallet['name'] ?? 'Shared Wallet';

    final colors = (isActive || isClosing)
        ? _paletteFor(walletName)
        : [Colors.grey.shade400, Colors.grey.shade600];

    final bool tappable = isActive || isClosing;

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── The Card ────────────────────────────────────────────────
          AspectRatio(
            aspectRatio: 2.2,
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(24),
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                splashColor: Colors.white.withOpacity(0.12),
                highlightColor: Colors.white.withOpacity(0.06),
                onTap: tappable
                    ? () async {
                        HapticFeedback.lightImpact();
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SharedWalletDetailPage(
                                walletId: wallet['wallet_id'],
                                userId: _userId!),
                          ),
                        );
                        loadData();
                      }
                    : null,
                child: Ink(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: colors,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: colors.last.withOpacity(0.5),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                        spreadRadius: -6,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Stack(
                      children: [
                        // Decorative orbs
                        Positioned(
                            top: -40, right: -30, child: _orb(180, 0.08)),
                        Positioned(
                            bottom: -60, right: 30, child: _orb(200, 0.06)),
                        Positioned(top: 30, left: -50, child: _orb(130, 0.05)),

                        Padding(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // ── TOP: balance + flag/status ──────────
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isPending ? '••••' : currencyCode,
                                          style: TextStyle(
                                            color:
                                                Colors.white.withOpacity(0.65),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 1,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          isPending
                                              ? 'Awaiting members'
                                              : balance.toStringAsFixed(2),
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: isPending ? 22 : 30,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: -1,
                                            height: 1,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),

                                  const SizedBox(width: 8),

                                  // Flag + status top-right
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _cardBadge(isActive
                                          ? 'Active'
                                          : isClosing
                                              ? 'Closing'
                                              : 'Pending'),
                                      const SizedBox(width: 8),
                                      _flagCircle(currencyCode),
                                    ],
                                  ),
                                ],
                              ),
                              const Spacer(),

                              // ── BOTTOM: wallet name + members ───────
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'WALLET',
                                          style: TextStyle(
                                            color:
                                                Colors.white.withOpacity(0.55),
                                            fontSize: 9,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 1.5,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          walletName.toUpperCase(),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.5,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      if (isOwner) ...[
                                        _cardBadge('OWNER'),
                                        const SizedBox(height: 6),
                                      ],
                                      _membersPill(activeMembers, totalMembers),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // ── Status strip below card ──────────────────────────────────
          if (isPending)
            _statusStrip(
              color: Colors.orange,
              icon: Icons.hourglass_top_rounded,
              text: 'Waiting for members to accept invitation',
            ),
          if (isClosing)
            _statusStrip(
              color: Colors.red,
              icon: CupertinoIcons.lock_fill,
              text: 'Closure in progress · Tap to review',
            ),
        ],
      ),
    );
  }

  // ── Card helpers ──────────────────────────────────────────────────────────

  Widget _orb(double size, double opacity) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withOpacity(opacity),
        ),
      );

  Widget _flagCircle(String currencyCode) => Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withOpacity(0.4), width: 1.5),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 6,
                offset: const Offset(0, 2)),
          ],
        ),
        child: ClipOval(
          child: Image.asset(
            CurrencyData.getCurrencyFlag(currencyCode),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              color: Colors.white.withOpacity(0.2),
              child: Center(
                child: Text(
                  currencyCode.isNotEmpty ? currencyCode[0] : '?',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _cardBadge(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.2),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withOpacity(0.3)),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 9,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
          ),
        ),
      );

  Widget _membersPill(int active, int total) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.18),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(CupertinoIcons.person_2_fill,
                size: 11, color: Colors.white.withOpacity(0.85)),
            const SizedBox(width: 4),
            Text(
              '$active/$total',
              style: TextStyle(
                color: Colors.white.withOpacity(0.9),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );

  Widget _statusStrip({
    required Color color,
    required IconData icon,
    required String text,
  }) =>
      Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.07),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.22)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 13, color: color.withOpacity(0.8)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color.withOpacity(0.85),
                ),
              ),
            ),
          ],
        ),
      );

  // ── INVITATIONS TAB ───────────────────────────────────────────────────────

  Widget _buildInvitations() {
    if (_invitations.isEmpty) {
      return _buildEmpty(
        icon: CupertinoIcons.envelope,
        title: 'No pending invitations',
        subtitle:
            'When someone invites you to a shared wallet, it will appear here.',
      );
    }

    return RefreshIndicator(
      color: AppColors.primaryPink,
      onRefresh: loadData,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
        itemCount: _invitations.length,
        itemBuilder: (context, i) => _buildInvitationCard(_invitations[i]),
      ),
    );
  }

  Widget _buildInvitationCard(Map<String, dynamic> inv) {
    final currencyCode = inv['currency_code'] ?? '';
    final walletName = inv['name'] ?? 'Shared Wallet';
    final colors = _paletteFor(walletName);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.primaryPink.withOpacity(0.15)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryPink.withOpacity(0.07),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          // Mini card preview
          Container(
            height: 110,
            margin: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: colors.last.withOpacity(0.4),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  Positioned(top: -20, right: -20, child: _orb(100, 0.08)),
                  Positioned(bottom: -30, left: 10, child: _orb(80, 0.06)),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              walletName.toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                            _flagCircle(currencyCode),
                          ],
                        ),
                        const Spacer(),
                        RichText(
                          text: TextSpan(
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withOpacity(0.75),
                            ),
                            children: [
                              const TextSpan(text: 'Invited by '),
                              TextSpan(
                                text: inv['invited_by_username'] ?? '',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white),
                              ),
                              TextSpan(text: '  ·  $currencyCode'),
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

          // Buttons
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _respondInvitation(inv['wallet_id'], 'decline');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      decoration: BoxDecoration(
                        color: AppColors.warningRed.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: AppColors.warningRed.withOpacity(0.3)),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'Decline',
                        style: TextStyle(
                          color: AppColors.warningRed,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      _respondInvitation(inv['wallet_id'], 'accept');
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryPinkGradient,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primaryPink.withOpacity(0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(CupertinoIcons.checkmark,
                              color: Colors.white, size: 14),
                          SizedBox(width: 6),
                          Text(
                            'Accept Invite',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── EMPTY STATE ───────────────────────────────────────────────────────────

  Widget _buildEmpty({
    required IconData icon,
    required String title,
    required String subtitle,
    String? buttonLabel,
    VoidCallback? onTap,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(alignment: Alignment.center, children: [
              Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                      color: AppColors.primaryPink.withOpacity(0.06),
                      shape: BoxShape.circle)),
              Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                      color: AppColors.primaryPink.withOpacity(0.1),
                      shape: BoxShape.circle)),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryPinkGradient,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                        color: AppColors.primaryPink.withOpacity(0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 6))
                  ],
                ),
                child: Icon(icon, size: 26, color: Colors.white),
              ),
            ]),
            const SizedBox(height: 24),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.getTextPrimaryColor(context))),
            const SizedBox(height: 10),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: AppColors.getTextSecondaryColor(context))),
            if (buttonLabel != null && onTap != null) ...[
              const SizedBox(height: 28),
              GestureDetector(
                onTap: onTap,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryPinkGradient,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                          color: AppColors.primaryPink.withOpacity(0.35),
                          blurRadius: 16,
                          offset: const Offset(0, 6))
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(CupertinoIcons.add,
                          color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      Text(buttonLabel,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 15)),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
