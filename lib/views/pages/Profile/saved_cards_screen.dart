// lib/views/screens/saved_cards_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/stripe_payment_service.dart';
import 'package:fyptest1/views/widgets/addMoney/add_card_sheet.dart';
import 'package:fyptest1/utils/auth_verifier.dart';

class SavedCardsScreen extends StatefulWidget {
  const SavedCardsScreen({super.key});

  @override
  State<SavedCardsScreen> createState() => _SavedCardsScreenState();
}

class _SavedCardsScreenState extends State<SavedCardsScreen>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;

  List<String> _allCurrencies = [];
  Map<String, List<Map<String, dynamic>>> _cardsByCurrency = {};

  /// Only currencies that have ≥1 card — these are the tabs shown.
  /// Falls back to all currencies if none have cards yet.
  List<String> _tabCurrencies = [];

  /// Whether the wallet stack is expanded, keyed by tab index
  final Map<int, bool> _expandedByTab = {};

  late TabController _tabController;

  static const List<List<Color>> _cardGradients = [
    [Color(0xFF0055A4), Color(0xFF00155B)],
    [Color(0xFF7C3AED), Color(0xFF4C1D95)],
    [Color(0xFF0D9488), Color(0xFF134E4A)],
    [Color(0xFFB45309), Color(0xFF78350F)],
    [Color(0xFFBE185D), Color(0xFF831843)],
    [Color(0xFF1D4ED8), Color(0xFF1E3A8A)],
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _verifySecurity());
  }

  Future<void> _verifySecurity() async {
    final verified = await verifyIdentity(
      context,
      reason: 'Confirm your identity to view saved cards',
    );
    if (verified) {
      _initData();
    } else {
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    _allCurrencies = StripePaymentService.getSupportedCurrencies();
    await _fetchAllCards();
  }

  Future<void> _fetchAllCards() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final Map<String, List<Map<String, dynamic>>> fetched = {};
    for (final currency in _allCurrencies) {
      final cards = await StripePaymentService.getSavedPaymentMethods(currency);
      fetched[currency] = cards;
    }

    if (!mounted) return;

    // Show tabs only for currencies that have cards.
    // If none have cards yet, fall back to all so user can still add.
    final withCards =
        _allCurrencies.where((c) => (fetched[c] ?? []).isNotEmpty).toList();
    final effectiveTabs = withCards.isEmpty ? _allCurrencies : withCards;

    setState(() {
      _cardsByCurrency = fetched;
      _tabCurrencies = effectiveTabs;
      _isLoading = false;
    });

    _tabController = TabController(
      length: _tabCurrencies.length,
      vsync: this,
    );
  }

  // ─── Add card ──────────────────────────────────────────────────────────────

  void _handleAddCard(String currency) {
    AddCardSheet.show(
      context,
      currency: currency,
      onCardSaved: (paymentMethod) async {
        await _fetchAllCards();
        if (mounted) {
          _showToast('Card successfully linked to your $currency wallet');
        }
      },
    );
  }

  void _showToast(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(children: [
          Icon(
            isError
                ? CupertinoIcons.xmark_circle
                : CupertinoIcons.checkmark_circle_fill,
            color: Colors.white,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(msg,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ]),
        backgroundColor: isError ? Colors.redAccent : const Color(0xFF34C759),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF2F2F7),
        body: Center(child: CupertinoActivityIndicator(radius: 14)),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          icon: const Icon(CupertinoIcons.back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Saved Cards',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: Colors.black87,
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: AppColors.primaryPink,
          unselectedLabelColor: Colors.grey,
          indicatorColor: AppColors.primaryPink,
          indicatorWeight: 2.5,
          labelStyle:
              const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          unselectedLabelStyle:
              const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
          // Plain currency label — no badge
          tabs: _tabCurrencies.map((c) => Tab(text: c)).toList(),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: _tabCurrencies.asMap().entries.map((entry) {
          final tabIndex = entry.key;
          final currency = entry.value;
          final cards = _cardsByCurrency[currency] ?? [];
          return _buildTabBody(tabIndex, currency, cards);
        }).toList(),
      ),
    );
  }

  // ─── Tab body ──────────────────────────────────────────────────────────────

  Widget _buildTabBody(
      int tabIndex, String currency, List<Map<String, dynamic>> cards) {
    if (cards.isEmpty) {
      return _buildEmptyState(currency);
    }

    final isExpanded = _expandedByTab[tabIndex] ?? false;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildWalletStack(tabIndex, cards, isExpanded),
          const SizedBox(height: 24),
          _buildAddButton(currency),
        ],
      ),
    );
  }

  // ─── Wallet stack ──────────────────────────────────────────────────────────
  //
  // Collapsed layout (downward stacking):
  //   Card 1 is fully visible at top (y = 0).
  //   Card 2 peeks below Card 1 (y = peekOffset).
  //   Card 3 peeks below Card 2 (y = peekOffset * 2).
  //   Card 1 has the highest z-index so it sits on top visually.
  //
  // Expanded layout:
  //   All cards laid out vertically with full height + gap.

  Widget _buildWalletStack(
      int tabIndex, List<Map<String, dynamic>> cards, bool isExpanded) {
    const double cardHeight = 192.0;
    const double peekOffset = 50.0;

    final double collapsedHeight = cardHeight + (cards.length - 1) * peekOffset;
    final double expandedHeight =
        cards.length * cardHeight + (cards.length - 1) * 16.0;

    return GestureDetector(
      onTap: () => setState(() => _expandedByTab[tabIndex] = !isExpanded),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
        height: isExpanded ? expandedHeight : collapsedHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: cards.asMap().entries.map((entry) {
            final index = entry.key;
            final cardData = entry.value;

            // Collapsed: index 0 (Card 1) at top, subsequent cards peek below
            final double collapsedTop = index * peekOffset;
            // Expanded: each card fully below the previous
            final double expandedTop = index * (cardHeight + 16.0);

            return AnimatedPositioned(
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeInOutCubic,
              top: isExpanded ? expandedTop : collapsedTop,
              left: 0,
              right: 0,
              child: _buildWalletCard(cardData, index),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildWalletCard(Map<String, dynamic> data, int index) {
    final card = data['card'] ?? {};
    final String brand = (card['brand'] ?? 'visa').toString().toLowerCase();
    final String last4 = card['last4'] ?? '0000';
    final int cardNumber = index + 1;

    final gradient = _cardGradients[index % _cardGradients.length];

    String brandLabel;
    switch (brand) {
      case 'mastercard':
        brandLabel = 'MASTERCARD';
        break;
      case 'amex':
        brandLabel = 'AMEX';
        break;
      default:
        brandLabel = 'VISA';
    }

    final String expMonth =
        card['exp_month']?.toString().padLeft(2, '0') ?? '--';
    final String expYear = card['exp_year']?.toString().length == 4
        ? card['exp_year'].toString().substring(2)
        : '--';

    return Container(
      height: 192,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: gradient.last.withOpacity(0.38),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Decorative circles
          Positioned(
            right: -24,
            top: -24,
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.07),
              ),
            ),
          ),
          Positioned(
            right: 30,
            bottom: -28,
            child: Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.06),
              ),
            ),
          ),
          // Card content
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      brandLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Card $cardNumber',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
                // Chip
                Container(
                  width: 34,
                  height: 24,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                ),
                // Card number
                Text(
                  '**** **** **** $last4',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 3,
                  ),
                ),
                // Only expiry — no holder, no added date
                _cardLabel('EXPIRES', '$expMonth/$expYear'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardLabel(String title, String val) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: Colors.white.withOpacity(0.65),
              fontSize: 9,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            val,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      );

  // ─── Empty state ───────────────────────────────────────────────────────────

  Widget _buildEmptyState(String currency) {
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
            child: Icon(
              CupertinoIcons.creditcard,
              size: 46,
              color: AppColors.primaryPink.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'No $currency Cards Yet',
            style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: Colors.black87),
          ),
          const SizedBox(height: 8),
          Text(
            'Add a card to start topping up your\n$currency wallet instantly',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 14, color: Colors.grey.shade500, height: 1.5),
          ),
          const SizedBox(height: 36),
          GestureDetector(
            onTap: () => _handleAddCard(currency),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFC8EAC), Color(0xFFF2709C)],
                ),
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryPink.withOpacity(0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(CupertinoIcons.add, color: Colors.white, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Add Card',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Add card button ───────────────────────────────────────────────────────

  Widget _buildAddButton(String currency) {
    return GestureDetector(
      onTap: () => _handleAddCard(currency),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
        decoration: BoxDecoration(
          // 使用更鲜艳的粉色背景，而不是简单的边框
          color: AppColors.primaryPink.withOpacity(0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: AppColors.primaryPink.withOpacity(0.2), width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                  // 这里的粉色渐变会更有视觉冲击力
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF74A4), Color(0xFFF25081)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryPink.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    )
                  ]),
              child:
                  const Icon(CupertinoIcons.add, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Link New Card',
                  style: TextStyle(
                      color: AppColors.primaryPink,
                      fontWeight: FontWeight.w800,
                      fontSize: 16),
                ),
                Text(
                  'Fast and secure payment',
                  style: TextStyle(
                      color: AppColors.primaryPink.withOpacity(0.6),
                      fontSize: 12,
                      fontWeight: FontWeight.w500),
                ),
              ],
            ),
            const Spacer(),
            Icon(CupertinoIcons.chevron_right,
                color: AppColors.primaryPink.withOpacity(0.4), size: 18),
          ],
        ),
      ),
    );
  }
}
