import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/services/notification_service.dart';
import 'package:intl/intl.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/utils/auth_verifier.dart';
import 'package:fyptest1/screens/auth/pin_setup_screen.dart';
import 'package:fyptest1/services/contacts_service.dart';

class ReceiptViewerPage extends StatelessWidget {
  final String receiptUrl;
  final String billTitle;

  const ReceiptViewerPage({
    super.key,
    required this.receiptUrl,
    required this.billTitle,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        leading: IconButton(
          icon: const Icon(CupertinoIcons.back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(billTitle,
            style: const TextStyle(color: Colors.white, fontSize: 16)),
      ),
      body: InteractiveViewer(
        minScale: 0.5,
        maxScale: 4.0,
        child: Center(
          child: Image.network(
            receiptUrl,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(
                    value: loadingProgress.expectedTotalBytes != null
                        ? loadingProgress.cumulativeBytesLoaded /
                            loadingProgress.expectedTotalBytes!
                        : null,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 16),
                  const Text('Loading receipt...',
                      style: TextStyle(color: Colors.white70)),
                ],
              );
            },
            errorBuilder: (context, error, stackTrace) => const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(CupertinoIcons.exclamationmark_circle,
                    color: Colors.white54, size: 48),
                SizedBox(height: 12),
                Text('Could not load receipt image',
                    style: TextStyle(color: Colors.white70)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class SplitBillDetailPage extends StatefulWidget {
  final String billId;
  final int userId;

  const SplitBillDetailPage({
    super.key,
    required this.billId,
    required this.userId,
  });

  @override
  State<SplitBillDetailPage> createState() => _SplitBillDetailPageState();
}

class _SplitBillDetailPageState extends State<SplitBillDetailPage> {
  Map<String, dynamic>? _bill;
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _selections = [];
  bool _loading = true;
  bool _isCreator = false;

  Map<int, int> _mySelections = {};
  Map<int, int> _creatorSelections = {};
  Map<int, int> _othersSelections = {};

  bool _paying = false;
  bool _autoAssigning = false;

  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _searching = false;

  // ── Contacts invite fields ─────────────────────────────────────────────────
  List<Map<String, dynamic>> _myContacts = [];
  bool _contactsLoaded = false;
  List<Map<String, dynamic>> _contactMatches = [];
  List<Map<String, dynamic>> _otherMatches = [];

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // ── Load ─────────────────────────────────────────────────────────────────────

  Future<void> _loadDetail() async {
    setState(() => _loading = true);
    try {
      final data =
          await ApiService.getSplitBillDetail(widget.billId, widget.userId);
      if (!mounted) return;

      final bill = data['bill'] as Map<String, dynamic>;
      final items = List<Map<String, dynamic>>.from(data['items'] ?? []);
      final members = List<Map<String, dynamic>>.from(data['members'] ?? []);
      final selections =
          List<Map<String, dynamic>>.from(data['selections'] ?? []);
      final isCreator = bill['created_by'] == widget.userId;
      final creatorId = bill['created_by'] as int;

      final mySel = <int, int>{};
      final creatorSel = <int, int>{};
      final othersSel = <int, int>{};

      for (final sel in selections) {
        final itemId = sel['item_id'] as int;
        final qty = sel['quantity'] as int;
        final uid = sel['user_id'] as int;
        if (uid == creatorId) {
          creatorSel[itemId] = qty;
          if (isCreator) mySel[itemId] = qty;
        } else if (uid == widget.userId) {
          mySel[itemId] = qty;
        } else {
          othersSel[itemId] = (othersSel[itemId] ?? 0) + qty;
        }
      }

      setState(() {
        _bill = bill;
        _items = items;
        _members = members;
        _selections = selections;
        _isCreator = isCreator;
        _mySelections = mySel;
        _creatorSelections = creatorSel;
        _othersSelections = othersSel;
        _loading = false;
      });

      // ── Auto-assign: trigger when this is the last unselected member ──────
      if (!isCreator && mySel.isEmpty) {
        final nonCreatorMembers =
            members.where((m) => m['user_id'] != creatorId).toList();

        // Other non-creator members who have already made selections
        final othersWhoSelected = nonCreatorMembers
            .where((m) => m['user_id'] != widget.userId)
            .where((m) => selections.any((s) => s['user_id'] == m['user_id']))
            .length;

        final otherNonCreatorCount = nonCreatorMembers
            .where((m) => m['user_id'] != widget.userId)
            .length;

        // Are there still unclaimed quantities?
        bool hasRemainingItems = false;
        for (final item in items) {
          final itemId = item['id'] as int;
          final totalQty = item['quantity'] as int;
          final takenQty = selections
              .where((s) => s['item_id'] == itemId)
              .fold<int>(0, (sum, s) => sum + (s['quantity'] as int));
          if (takenQty < totalQty) {
            hasRemainingItems = true;
            break;
          }
        }

        // Auto-assign when all others have selected AND there are leftovers
        if (othersWhoSelected >= otherNonCreatorCount && hasRemainingItems) {
          await _autoAssignRemainder();
        }
      }
    } catch (e) {
      debugPrint('Error loading bill detail: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── Auto-assign remaining items to last member ───────────────────────────────

  Future<void> _autoAssignRemainder() async {
    setState(() => _autoAssigning = true);
    try {
      final toAssign = <Map<String, dynamic>>[];
      for (final item in _items) {
        final itemId = item['id'] as int;
        final totalQty = item['quantity'] as int;
        final takenQty = _selections
            .where((s) => s['item_id'] == itemId)
            .fold<int>(0, (sum, s) => sum + (s['quantity'] as int));
        final remaining = totalQty - takenQty;
        if (remaining > 0) {
          toAssign.add({'itemId': itemId, 'quantity': remaining});
        }
      }
      if (toAssign.isNotEmpty) {
        await ApiService.selectBillItems(
          billId: widget.billId,
          userId: widget.userId,
          selections: toAssign,
        );
        await _loadDetail();
      }
    } catch (e) {
      debugPrint('Auto-assign error: $e');
    } finally {
      if (mounted) setState(() => _autoAssigning = false);
    }
  }

  // ── Calculation helpers ──────────────────────────────────────────────────────

  double _unitPrice(Map<String, dynamic> item) {
    final price = double.tryParse(item['price'].toString()) ?? 0;
    final qty = item['quantity'] as int;
    return qty > 1 ? price / qty : price;
  }

  double get _mySubtotal {
    double t = 0;
    for (final item in _items) {
      final itemId = item['id'] as int;
      final qty = _mySelections[itemId] ?? 0;
      t += _unitPrice(item) * qty;
    }
    return t;
  }

  double get _myServiceCharge =>
      _mySubtotal *
      (double.tryParse(_bill?['service_charge_pct'].toString() ?? '0') ?? 0) /
      100;

  double get _myTax {
    final pct =
        (double.tryParse(_bill?['tax_pct'].toString() ?? '0') ?? 0) / 100;
    return (_mySubtotal + _myServiceCharge) * pct;
  }

  double get _myTotal => _mySubtotal + _myServiceCharge + _myTax;

  int _availableForMe(Map<String, dynamic> item) {
    final itemId = item['id'] as int;
    final totalQty = item['quantity'] as int;
    final creatorQty = _creatorSelections[itemId] ?? 0;
    final othersQty = _othersSelections[itemId] ?? 0;
    final myQty = _mySelections[itemId] ?? 0;
    return totalQty - creatorQty - othersQty - myQty;
  }

  // Returns true if unchecking/decreasing would leave an item with no owner.
  // Covers both 2-person and N-person last-member scenarios.
  bool _isLastMemberForItem(Map<String, dynamic> item) {
    // Only lock when:
    //   1. I have selected this item, AND
    //   2. Every other non-creator member has already made their selections
    //      (meaning auto-assign has fired and I got the remainder), AND
    //   3. If I remove my qty, the item would be fully unclaimed
    final itemId = item['id'] as int;
    final totalQty = item['quantity'] as int;
    final myQty = _mySelections[itemId] ?? 0;
    if (myQty == 0) return false;

    final creatorId = _bill?['created_by'] as int? ?? -1;

    // Check whether all other non-creator members have selections on record
    final otherNonCreatorMembers = _members
        .where(
            (m) => m['user_id'] != widget.userId && m['user_id'] != creatorId)
        .toList();

    final allOthersHaveSelected = otherNonCreatorMembers.every((m) {
      final uid = m['user_id'] as int;
      return _selections.any((s) => s['user_id'] == uid);
    });

    // If other members haven't finished selecting yet, don't lock anyone
    if (!allOthersHaveSelected) return false;

    // Units claimed by everyone except me (server-confirmed selections)
    final othersQty = _selections
        .where((s) => s['item_id'] == itemId && s['user_id'] != widget.userId)
        .fold<int>(0, (sum, s) => sum + (s['quantity'] as int));

    // Lock only if removing my selection leaves the item unclaimed
    final remainingIfILeave = totalQty - othersQty;
    return remainingIfILeave <= myQty;
  }

  List<Map<String, dynamic>> _paidMembersForItem(int itemId) {
    final result = <Map<String, dynamic>>[];
    final creatorId = _bill!['created_by'] as int;
    for (final sel in _selections) {
      final uid = sel['user_id'] as int;
      if (uid == creatorId) continue;
      if ((sel['item_id'] as int) != itemId) continue;
      final qty = sel['quantity'] as int;
      if (qty <= 0) continue;
      final member = _members.firstWhere(
        (m) => m['user_id'] == uid,
        orElse: () => {'username': 'Unknown', 'status': 'pending'},
      );
      if (member['status'] == 'paid') {
        result.add({'username': member['username'] ?? 'Unknown', 'qty': qty});
      }
    }
    return result;
  }

  List<Map<String, dynamic>> _otherMembersForItem(int itemId) {
    final result = <Map<String, dynamic>>[];
    final creatorId = _bill!['created_by'] as int;
    for (final sel in _selections) {
      final uid = sel['user_id'] as int;
      if (uid == creatorId) continue;
      if (uid == widget.userId) continue;
      if ((sel['item_id'] as int) != itemId) continue;
      final qty = sel['quantity'] as int;
      if (qty <= 0) continue;
      final member = _members.firstWhere(
        (m) => m['user_id'] == uid,
        orElse: () => {'username': 'Unknown', 'status': 'pending'},
      );
      result.add({
        'username': member['username'] ?? 'Unknown',
        'qty': qty,
        'isPaid': member['status'] == 'paid',
      });
    }
    return result;
  }

  String? get _receiptFullUrl {
    final raw = _bill?['receipt_image'] as String?;
    if (raw == null || raw.isEmpty) return null;
    if (raw.startsWith('http')) return raw;
    return '${ApiService.baseUrl.replaceAll('/api', '')}$raw';
  }

  void _viewReceipt() {
    final url = _receiptFullUrl;
    if (url == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReceiptViewerPage(
          receiptUrl: url,
          billTitle: _bill?['title'] ?? 'Receipt',
        ),
      ),
    );
  }

  // ── Pay ──────────────────────────────────────────────────────────────────────

  Future<void> _pay() async {
    final hasUnsaved = _mySelections.entries.any((e) => e.value > 0);
    if (hasUnsaved) {
      try {
        final sels = _mySelections.entries
            .where((e) => e.value > 0)
            .map((e) => {'itemId': e.key, 'quantity': e.value})
            .toList();
        await ApiService.selectBillItems(
            billId: widget.billId, userId: widget.userId, selections: sels);
        await _loadDetail();
      } catch (e) {
        _showSnack('Failed to save selections', isError: true);
        return;
      }
    }

    if (_myTotal <= 0) {
      _showSnack('No amount to pay', isError: true);
      return;
    }

    final currency = _bill?['currency_code'] ?? '';
    Map<String, dynamic>? options;
    try {
      options = await ApiService.getSplitBillPaymentOptions(
          billId: widget.billId, userId: widget.userId);
    } catch (e) {
      _showSnack('Failed to load payment options', isError: true);
      return;
    }

    final result = await _showPaymentSourceSheet(options, currency);
    if (result == null) return;
    final source = result['source'] as String;
    final walletId = result['walletId'] as String?;
    final walletName = result['walletName'] as String?; 

    // Go straight to PIN verification — no confirm dialog needed
    await _verifyPinAndPay(source, walletId, walletName);
  }

  Future<void> _verifyPinAndPay(String source, String? walletId, String? walletName) async {
    final hasPIN = await AuthService.hasPINSetup();
    if (!hasPIN) {
      final shouldSetup = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Security Verification'),
          content: const Text(
              'For your security, please set up your payment PIN on this device before proceeding.'),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text('Cancel',
                    style: TextStyle(
                        color: AppColors.getTextSecondaryColor(context)))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryPink,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8))),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Set Up PIN',
                  style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
      if (shouldSetup == true && mounted) {
        final ok = await Navigator.push<bool>(context,
            MaterialPageRoute(builder: (context) => const PINSetupScreen()));
        if (ok == true) return _verifyPinAndPay(source, walletId, walletName);
      }
      return;
    }
    final verified = await verifyIdentity(context);
    if (!verified) return;
    await _executePay(source, walletId, walletName);
  }

  Future<void> _executePay(String source, String? walletId, String? walletName) async {
    setState(() => _paying = true);
    try {
      final result = await ApiService.paySplitBill(
          billId: widget.billId,
          userId: widget.userId,
          source: source,
          walletId: walletId);
      if (!mounted) return;
      setState(() => _paying = false);
      final currency = _bill?['currency_code'] ?? '';
      final amountPaid = (result['amountPaid'] as num?)?.toDouble() ?? _myTotal;
      final ownerName = _bill?['creator_username'] as String? ?? '';
      final billTitle = _bill?['title'] as String? ?? '';

      final body = source == 'shared_wallet' && walletName != null
          ? '$currency ${amountPaid.toStringAsFixed(2)} for "$billTitle" has been successfully transferred to $ownerName using $walletName.'
          : '$currency ${amountPaid.toStringAsFixed(2)} for "$billTitle" has been successfully transferred to $ownerName.';

      await NotificationService.showGenericNotification(
        title: 'Transfer Successful',
        body: body,
      );
      _showPaymentSuccess(
        currency: currency,
        amount: amountPaid,
        billTitle: billTitle,
        ownerName: ownerName,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _paying = false);
        _showPaymentResult(isSuccess: false, message: e.toString());
      }
    }
  }

  // ── Success / fail full-screen result (same style as RecipientPage) ─────────

  void _showPaymentSuccess({
    required String currency,
    required double amount,
    required String billTitle,
    required String ownerName,
  }) {
    HapticFeedback.heavyImpact();
    final formattedDate =
        DateFormat('dd/MM/yyyy HH:mm:ss').format(DateTime.now());

    // Green theme — same as RecipientPage success
    const mainColor = Color(0xFFA8FF60);
    const bgColors = [
      Color(0xFF1B4332),
      Color(0xFF2D5016),
      Color(0xFF081C15),
    ];
    const btnColor = mainColor;
    const btnTextColor = Color(0xFF081C15);

    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (dialogCtx, _, __) => Scaffold(
        backgroundColor: Colors.transparent,
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: bgColors,
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Spacer(),
                  // Elastic bounce animation
                  TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.elasticOut,
                    tween: Tween(begin: 0, end: 1),
                    builder: (_, v, __) => Transform.scale(
                      scale: v,
                      child: Image.asset(
                        'assets/correct.png',
                        width: 180,
                        height: 180,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            color: mainColor.withOpacity(0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            CupertinoIcons.checkmark_circle_fill,
                            color: mainColor,
                            size: 60,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'TRANSFER SUCCESS',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: mainColor,
                      letterSpacing: 2,
                      shadows: [
                        Shadow(
                          offset: Offset(1, 2),
                          blurRadius: 4,
                          color: Color(0x80000000),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '$currency ${amount.toStringAsFixed(2)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 42,
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 32),
                  // Receipt card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: mainColor.withOpacity(0.3)),
                    ),
                    child: Column(children: [
                      _resultRow('Receiver', ownerName.toUpperCase()),
                      const SizedBox(height: 16),
                      _resultRow('Remark', billTitle),
                      const SizedBox(height: 16),
                      _resultRow('Date & Time', formattedDate),
                    ]),
                  ),
                  const Spacer(),
                  // CONTINUE button
                  Container(
                    width: double.infinity,
                    height: 60,
                    decoration: BoxDecoration(
                      color: btnColor,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: btnColor.withOpacity(0.4),
                          blurRadius: 15,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(30),
                        onTap: () {
                          Navigator.of(dialogCtx).pop(); // close success page
                          Navigator.of(context).pop(true); // back to list
                        },
                        child: const Center(
                          child: Text(
                            'CONTINUE',
                            style: TextStyle(
                              color: btnTextColor,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showPaymentResult({required bool isSuccess, required String message}) {
    HapticFeedback.heavyImpact();
    // Fail theme — red, same as RecipientPage
    const mainColor = Color(0xFFFF4D4D);
    const bgColors = [
      Color(0xFFF0151536),
      Color(0xFF6D1F2C),
      Color(0xFF4A1625),
    ];

    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (dialogCtx, _, __) => Scaffold(
        backgroundColor: Colors.transparent,
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: bgColors,
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Spacer(),
                  TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.elasticOut,
                    tween: Tween(begin: 0, end: 1),
                    builder: (_, v, __) => Transform.scale(
                      scale: v,
                      child: Image.asset(
                        'assets/exclamationMark.png',
                        width: 220,
                        height: 220,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                          CupertinoIcons.xmark_circle_fill,
                          color: mainColor,
                          size: 100,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'PAYMENT FAILED',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      color: mainColor,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      message.replaceAll('Exception: ', ''),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: double.infinity,
                    height: 60,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE50914),
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.red.withOpacity(0.4),
                          blurRadius: 15,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(30),
                        onTap: () => Navigator.of(dialogCtx).pop(),
                        child: const Center(
                          child: Text(
                            'TRY AGAIN',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _resultRow(String label, String value) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 14, color: Colors.white70)),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );

  Future<Map<String, dynamic>?> _showPaymentSourceSheet(
      Map<String, dynamic> options, String currency) async {
    final personalBalance =
        double.tryParse(options['personalBalance'].toString()) ?? 0;
    final sharedWallets =
        List<Map<String, dynamic>>.from(options['sharedWallets'] ?? []);
    final hasEnough = personalBalance >= _myTotal;

    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: AppColors.getSurfaceColor(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Pay with',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.getTextPrimaryColor(context))),
              const SizedBox(height: 6),
              Text('Amount: $currency ${_myTotal.toStringAsFixed(2)}',
                  style: TextStyle(
                      fontSize: 13,
                      color: AppColors.getTextSecondaryColor(context))),
              const SizedBox(height: 20),
              _paySourceTile(
                ctx: ctx,
                icon: CupertinoIcons.money_dollar,
                title: 'Personal Wallet',
                subtitle:
                    '$currency ${personalBalance.toStringAsFixed(2)} available',
                hasEnough: hasEnough,
                onTap: hasEnough
                    ? () => Navigator.pop(ctx, {'source': 'personal'})
                    : null,
              ),
              ...sharedWallets.map((w) {
                final bal = double.tryParse(w['balance'].toString()) ?? 0;
                final enough = bal >= _myTotal;
                return Column(children: [
                  const SizedBox(height: 10),
                  _paySourceTile(
                    ctx: ctx,
                    icon: CupertinoIcons.creditcard,
                    title: w['name'] as String,
                    subtitle: '$currency ${bal.toStringAsFixed(2)} available',
                    hasEnough: enough,
                    isShared: true,
                    onTap: enough
                        ? () => Navigator.pop(ctx, {
                              'source': 'shared_wallet',
                              'walletId': w['walletId'],
                              'walletName': w['name'],
                            })
                        : null,
                  ),
                ]);
              }),
              const SizedBox(height: 16),
            ]),
      ),
    );
  }

  Widget _paySourceTile({
    required BuildContext ctx,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool hasEnough,
    bool isShared = false,
    VoidCallback? onTap,
  }) =>
      GestureDetector(
        onTap: onTap,
        child: AnimatedOpacity(
          opacity: hasEnough ? 1.0 : 0.4,
          duration: const Duration(milliseconds: 150),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: hasEnough
                  ? AppColors.primaryPink.withOpacity(0.06)
                  : AppColors.getCardColor(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: hasEnough
                    ? AppColors.primaryPink.withOpacity(0.3)
                    : AppColors.getDividerColor(context),
              ),
            ),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: hasEnough
                      ? AppColors.primaryPink.withOpacity(0.12)
                      : Colors.grey.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon,
                    color: hasEnough ? AppColors.primaryPink : Colors.grey,
                    size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Text(title,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: hasEnough
                                    ? AppColors.getTextPrimaryColor(context)
                                    : AppColors.getTextSecondaryColor(
                                        context))),
                        if (isShared) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                                color: AppColors.primaryPink.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(4)),
                            child: const Text('Shared',
                                style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryPink)),
                          ),
                        ],
                      ]),
                      Text(
                        hasEnough ? subtitle : '$subtitle · Insufficient',
                        style: TextStyle(
                            fontSize: 12,
                            color: hasEnough
                                ? AppColors.getTextSecondaryColor(context)
                                : AppColors.warningRed),
                      ),
                    ]),
              ),
              if (hasEnough)
                const Icon(CupertinoIcons.chevron_right,
                    color: AppColors.primaryPink, size: 20),
            ]),
          ),
        ),
      );

  Widget _confirmRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style:
                    TextStyle(color: AppColors.getTextSecondaryColor(context))),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red : Colors.green,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  // ── Scaffold ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_loading || _bill == null) {
      return Scaffold(
        backgroundColor: AppColors.getBackgroundColor(context),
        appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
        body: const Center(
            child: CircularProgressIndicator(color: AppColors.primaryPink)),
      );
    }
    if (_autoAssigning) {
      return Scaffold(
        backgroundColor: AppColors.getBackgroundColor(context),
        appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
        body: const Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            CircularProgressIndicator(color: AppColors.primaryPink),
            SizedBox(height: 16),
            Text('Calculating your share...'),
          ]),
        ),
      );
    }

    final status = _bill!['status'] ?? 'open';
    final currency = _bill!['currency_code'] ?? '';
    final isOpen = status == 'open';
    final myMember = _members.firstWhere((m) => m['user_id'] == widget.userId,
        orElse: () => {});
    final myStatus = myMember['status'] ?? 'pending';
    final alreadyPaid = myStatus == 'paid';
    final scPct = double.tryParse(_bill!['service_charge_pct'].toString()) ?? 0;
    final taxPct = double.tryParse(_bill!['tax_pct'].toString()) ?? 0;
    final creatorId = _bill!['created_by'] as int;
    final creatorName = _bill!['creator_username'] ?? 'Creator';
    final hasReceipt = _receiptFullUrl != null;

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
        title: Text(_bill!['title'] ?? 'Bill',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.getTextPrimaryColor(context))),
        actions: [
          if (hasReceipt)
            IconButton(
              tooltip: 'View Receipt',
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.12),
                    shape: BoxShape.circle),
                child: Icon(CupertinoIcons.doc_text_viewfinder,
                    color: Colors.green.shade600, size: 20),
              ),
              onPressed: _viewReceipt,
            ),
          if (_isCreator && isOpen)
            IconButton(
              icon: const Icon(CupertinoIcons.person_add,
                  color: AppColors.primaryPink),
              onPressed: _showInviteDialog,
            ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primaryPink,
        onRefresh: _loadDetail,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _buildStatusBanner(status, currency),
            const SizedBox(height: 20),
            if (hasReceipt) ...[
              _buildReceiptBanner(),
              const SizedBox(height: 16),
            ],
            _sectionTitle('Items'),
            const SizedBox(height: 10),
            ..._items.map((item) => _buildItemTile(
                  item,
                  isOpen: isOpen,
                  alreadyPaid: alreadyPaid,
                  currency: currency,
                  creatorId: creatorId,
                  creatorName: creatorName,
                )),
            if (scPct > 0 || taxPct > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(10)),
                child: Column(children: [
                  if (scPct > 0)
                    _infoRow('Service Charge',
                        '${scPct.toStringAsFixed(0)}% of your items'),
                  if (taxPct > 0)
                    _infoRow('Tax',
                        '${taxPct.toStringAsFixed(0)}% of subtotal + SC'),
                ]),
              ),
            ],
            const SizedBox(height: 24),
            if (!_isCreator) ...[
              _sectionTitle('My Total'),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: AppColors.getCardColor(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: AppColors.primaryPink.withOpacity(0.2))),
                child: Column(children: [
                  _summaryRow('Subtotal',
                      '$currency ${_mySubtotal.toStringAsFixed(2)}'),
                  if (scPct > 0)
                    _summaryRow('Service Charge',
                        '$currency ${_myServiceCharge.toStringAsFixed(2)}'),
                  if (taxPct > 0)
                    _summaryRow(
                        'Tax', '$currency ${_myTax.toStringAsFixed(2)}'),
                  const Divider(height: 16),
                  _summaryRow(
                      'Total', '$currency ${_myTotal.toStringAsFixed(2)}',
                      isBold: true),
                ]),
              ),
              const SizedBox(height: 16),
            ],
            _sectionTitle('Members'),
            const SizedBox(height: 10),
            ..._members.map((m) => _buildMemberRow(m, currency)),
            const SizedBox(height: 32),
          ]),
        ),
      ),
      bottomNavigationBar: _buildBottomBar(isOpen, alreadyPaid, currency),
    );
  }

  // ── Banners ──────────────────────────────────────────────────────────────────

  Widget _buildReceiptBanner() => GestureDetector(
        onTap: _viewReceipt,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.green.withOpacity(0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.green.withOpacity(0.25)),
          ),
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8)),
              child: Icon(CupertinoIcons.doc_text_viewfinder,
                  color: Colors.green.shade600, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Receipt attached',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.green.shade700)),
                    Text('Tap to view the original receipt image',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppColors.getTextSecondaryColor(context))),
                  ]),
            ),
            Icon(CupertinoIcons.chevron_right,
                color: Colors.green.shade600, size: 16),
          ]),
        ),
      );

  Widget _buildStatusBanner(String status, String currency) {
    if (status == 'settled') {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Colors.green.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.green.withOpacity(0.25))),
        child: Row(children: [
          Icon(CupertinoIcons.checkmark_circle_fill,
              color: Colors.green.shade600, size: 20),
          const SizedBox(width: 10),
          Text('All settled up!',
              style: TextStyle(
                  fontWeight: FontWeight.w700, color: Colors.green.shade600)),
        ]),
      );
    }
    final total = double.tryParse(_bill!['total_amount'].toString()) ?? 0;
    final cId = _bill!['created_by'] as int;
    final ncMembers = _members.where((m) => m['user_id'] != cId).toList();
    final paidCount = ncMembers.where((m) => m['status'] == 'paid').length;
    final mCount = ncMembers.length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primaryPink.withOpacity(0.12),
            AppColors.darkPink.withOpacity(0.06),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primaryPink.withOpacity(0.2)),
      ),
      child: Row(children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Total Bill',
                style: TextStyle(
                    fontSize: 12,
                    color: AppColors.getTextSecondaryColor(context))),
            Text('$currency ${total.toStringAsFixed(2)}',
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primaryPink)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$paidCount / $mCount paid',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.getTextPrimaryColor(context))),
          const SizedBox(height: 4),
          Text('by ${_bill!['creator_username'] ?? ''}',
              style: TextStyle(
                  fontSize: 11,
                  color: AppColors.getTextSecondaryColor(context))),
        ]),
      ]),
    );
  }

  // ── Item tile ────────────────────────────────────────────────────────────────

  Widget _buildItemTile(
    Map<String, dynamic> item, {
    required bool isOpen,
    required bool alreadyPaid,
    required String currency,
    required int creatorId,
    required String creatorName,
  }) {
    final itemId = item['id'] as int;
    final totalQty = item['quantity'] as int;
    final unitPx = _unitPrice(item);
    final myQty = _mySelections[itemId] ?? 0;
    final creatorQty = _creatorSelections[itemId] ?? 0;
    final availableMore = _availableForMe(item);
    final allTakenByCreator = creatorQty >= totalQty;
    final paidByCreator = creatorQty > 0;
    final canSelect = !_isCreator && isOpen && !alreadyPaid;
    final isLastForItem = _isLastMemberForItem(item);

    final paidMembers =
        _isCreator ? _paidMembersForItem(itemId) : <Map<String, dynamic>>[];
    final someonePaid = paidMembers.isNotEmpty;
    final otherMembers =
        !_isCreator ? _otherMembersForItem(itemId) : <Map<String, dynamic>>[];
    final othersQtyTotal =
        otherMembers.fold<int>(0, (sum, o) => sum + (o['qty'] as int));

    Color tileBg;
    Color tileBorderColor;
    if (_isCreator) {
      if (creatorQty > 0) {
        tileBg = AppColors.primaryPink.withOpacity(0.06);
        tileBorderColor = AppColors.primaryPink.withOpacity(0.3);
      } else if (someonePaid) {
        tileBg = Colors.green.withOpacity(0.05);
        tileBorderColor = Colors.green.withOpacity(0.3);
      } else {
        tileBg = Colors.grey.withOpacity(0.04);
        tileBorderColor = Colors.grey.withOpacity(0.18);
      }
    } else {
      if (myQty > 0) {
        tileBg = AppColors.primaryPink.withOpacity(0.06);
        tileBorderColor = AppColors.primaryPink.withOpacity(0.3);
      } else if (paidByCreator && creatorQty >= totalQty) {
        tileBg = Colors.green.withOpacity(0.04);
        tileBorderColor = Colors.green.withOpacity(0.3);
      } else if (othersQtyTotal > 0) {
        tileBg = Colors.green.withOpacity(0.04);
        tileBorderColor = Colors.green.withOpacity(0.3);
      } else {
        tileBg = AppColors.getCardColor(context);
        tileBorderColor = AppColors.getDividerColor(context);
      }
    }

    final bool hasTag = _isCreator
        ? (creatorQty > 0 || someonePaid)
        : (paidByCreator ||
            (myQty > 0 && alreadyPaid) ||
            otherMembers.isNotEmpty);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: tileBorderColor)),
      child: Column(children: [
        // ── Main row ────────────────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: tileBg,
            borderRadius: hasTag
                ? const BorderRadius.only(
                    topLeft: Radius.circular(12), topRight: Radius.circular(12))
                : BorderRadius.circular(12),
          ),
          child: Row(children: [
            _buildItemIcon(
              isCreator: _isCreator,
              creatorQty: creatorQty,
              someonePaid: someonePaid,
              myQty: myQty,
              allTakenByCreator: allTakenByCreator,
              canSelect: canSelect,
              totalQty: totalQty,
              availableMore: availableMore,
              itemId: itemId,
              othersQtyTotal: othersQtyTotal,
              isLastForItem: isLastForItem,
            ),
            Expanded(
              child: Opacity(
                opacity:
                    (_isCreator && creatorQty == 0 && !someonePaid) ? 0.5 : 1.0,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item['name'] ?? '',
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: AppColors.getTextPrimaryColor(context))),
                      if (totalQty > 1)
                        Text(
                          '$currency ${unitPx.toStringAsFixed(2)} each · $totalQty pcs',
                          style: TextStyle(
                              fontSize: 11,
                              color: AppColors.getTextSecondaryColor(context)),
                        ),
                    ]),
              ),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(
                _isCreator
                    ? (creatorQty > 0
                        ? '$currency ${(unitPx * creatorQty).toStringAsFixed(2)}'
                        : '$currency ${(unitPx * totalQty).toStringAsFixed(2)}')
                    : (myQty > 0
                        ? '$currency ${(unitPx * myQty).toStringAsFixed(2)}'
                        : '$currency ${(unitPx * totalQty).toStringAsFixed(2)}'),
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _isCreator
                        ? AppColors.primaryPink
                        : (myQty > 0
                            ? AppColors.primaryPink
                            : AppColors.getTextSecondaryColor(context))),
              ),
              if (totalQty > 1)
                Text(
                  _isCreator && creatorQty > 0
                      ? '$creatorQty × ${unitPx.toStringAsFixed(2)}'
                      : !_isCreator && myQty > 0
                          ? '$myQty × ${unitPx.toStringAsFixed(2)}'
                          : '',
                  style: TextStyle(
                      fontSize: 10,
                      color: AppColors.getTextSecondaryColor(context)),
                ),
            ]),
          ]),
        ),

        // ── Tags ────────────────────────────────────────────────────────────
        if (_isCreator && creatorQty > 0)
          _buildTag(
            icon: CupertinoIcons.checkmark_circle_fill,
            label: creatorQty == totalQty
                ? 'Paid by you'
                : '$creatorQty paid by you',
            color: AppColors.primaryPink,
            bgColor: AppColors.primaryPink.withOpacity(0.07),
            isLast: paidMembers.isEmpty,
          ),

        if (_isCreator)
          ...paidMembers.asMap().entries.map((e) {
            final info = e.value;
            return _buildTag(
              icon: CupertinoIcons.checkmark_circle_fill,
              label:
                  '${info['qty'] == totalQty ? '' : '${info['qty']} '}Paid by ${info['username']}',
              color: Colors.green.shade600,
              bgColor: Colors.green.withOpacity(0.07),
              isLast: e.key == paidMembers.length - 1,
            );
          }),

        if (!_isCreator && paidByCreator)
          _buildTag(
            icon: CupertinoIcons.checkmark_circle_fill,
            label: creatorQty == totalQty
                ? 'Paid by $creatorName'
                : '$creatorQty paid by $creatorName',
            color: Colors.green.shade600,
            bgColor: Colors.green.withOpacity(0.07),
            isLast: myQty == 0 && otherMembers.isEmpty && !alreadyPaid,
          ),

        if (!_isCreator && myQty > 0 && alreadyPaid)
          _buildTag(
            icon: CupertinoIcons.checkmark_circle_fill,
            label: myQty == totalQty ? 'Paid by you' : '$myQty paid by you',
            color: AppColors.primaryPink,
            bgColor: AppColors.primaryPink.withOpacity(0.07),
            isLast: otherMembers.isEmpty,
          ),

        if (!_isCreator)
          ...otherMembers.asMap().entries.map((e) {
            final info = e.value;
            final isPaid = info['isPaid'] as bool;
            final qty = info['qty'] as int;
            final name = info['username'] as String;
            return _buildTag(
              icon: CupertinoIcons.checkmark_circle_fill,
              label: isPaid
                  ? (qty == totalQty ? 'Paid by $name' : '$qty paid by $name')
                  : (qty == totalQty
                      ? 'Selected by $name'
                      : '$qty selected by $name'),
              color: Colors.green.shade600,
              bgColor: Colors.green.withOpacity(0.07),
              isLast: e.key == otherMembers.length - 1,
            );
          }),
      ]),
    );
  }

  // ── Item icon ────────────────────────────────────────────────────────────────
  // isLastForItem = true means unchecking would leave item unclaimed (bad debt)

  Widget _buildItemIcon({
    required bool isCreator,
    required int creatorQty,
    required bool someonePaid,
    required int myQty,
    required bool allTakenByCreator,
    required bool canSelect,
    required int totalQty,
    required int availableMore,
    required int itemId,
    required int othersQtyTotal,
    required bool isLastForItem,
  }) {
    if (canSelect) {
      if (allTakenByCreator || othersQtyTotal >= totalQty) {
        return _circleIcon(CupertinoIcons.check_mark, Colors.green.shade600,
            Colors.green.withOpacity(0.15));
      } else if (totalQty == 1) {
        if (isLastForItem) {
          // Locked — cannot uncheck, would cause bad debt
          return Container(
            width: 28,
            height: 28,
            margin: const EdgeInsets.only(right: 4),
            decoration: BoxDecoration(
                color: AppColors.primaryPink.withOpacity(0.12),
                shape: BoxShape.circle),
            child: const Icon(CupertinoIcons.lock_fill,
                size: 13, color: AppColors.primaryPink),
          );
        }
        return Checkbox(
          value: myQty > 0,
          onChanged: (v) => setState(() {
            if (v == true) {
              if (availableMore > 0) _mySelections[itemId] = 1;
            } else {
              _mySelections[itemId] = 0;
            }
          }),
          activeColor: AppColors.primaryPink,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        );
      } else {
        // Multi-unit stepper — minus disabled when isLastForItem
        final canDecrease = myQty > 0 && !isLastForItem;
        return Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            icon: Icon(
              CupertinoIcons.minus_circle_fill,
              size: 20,
              color: canDecrease
                  ? AppColors.primaryPink
                  : AppColors.primaryPink.withOpacity(0.25),
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: canDecrease
                ? () => setState(() => _mySelections[itemId] = myQty - 1)
                : null,
          ),
          SizedBox(
            width: 24,
            child: Text('$myQty',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          IconButton(
            icon: const Icon(CupertinoIcons.add_circled_solid,
                size: 20, color: AppColors.primaryPink),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: availableMore > 0
                ? () => setState(() => _mySelections[itemId] = myQty + 1)
                : null,
          ),
        ]);
      }
    } else if (isCreator) {
      if (creatorQty > 0) {
        return _circleIcon(CupertinoIcons.check_mark, AppColors.primaryPink,
            AppColors.primaryPink.withOpacity(0.15));
      } else if (someonePaid) {
        return _circleIcon(CupertinoIcons.check_mark, Colors.green.shade600,
            Colors.green.withOpacity(0.15));
      } else {
        return const SizedBox(width: 32, height: 28);
      }
    } else {
      if (myQty > 0) {
        return _circleIcon(CupertinoIcons.check_mark, AppColors.primaryPink,
            AppColors.primaryPink.withOpacity(0.15));
      } else if (allTakenByCreator || othersQtyTotal > 0) {
        return _circleIcon(CupertinoIcons.check_mark, Colors.green.shade600,
            Colors.green.withOpacity(0.15));
      } else {
        return const SizedBox(width: 32, height: 28);
      }
    }
  }

  Widget _circleIcon(IconData icon, Color iconColor, Color bgColor) =>
      Container(
        width: 28,
        height: 28,
        margin: const EdgeInsets.only(right: 4),
        decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
        child: Icon(icon, size: 14, color: iconColor),
      );

  Widget _buildTag({
    required IconData icon,
    required String label,
    required Color color,
    required Color bgColor,
    required bool isLast,
  }) =>
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(isLast ? 12 : 0),
            bottomRight: Radius.circular(isLast ? 12 : 0),
          ),
        ),
        child: Row(children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w600, color: color)),
        ]),
      );

  // ── Member row ───────────────────────────────────────────────────────────────

  Widget _buildMemberRow(Map<String, dynamic> member, String currency) {
    final isPaid = member['status'] == 'paid';
    final isMe = member['user_id'] == widget.userId;
    final isCreatorMember = member['user_id'] == _bill!['created_by'];
    final amountOwed = double.tryParse(member['amount_owed'].toString()) ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
          color: AppColors.getCardColor(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.getDividerColor(context))),
      child: Row(children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: isPaid
              ? Colors.green.withOpacity(0.15)
              : AppColors.primaryPink.withOpacity(0.15),
          child: Text((member['username'] ?? 'U')[0].toUpperCase(),
              style: TextStyle(
                  color: isPaid ? Colors.green : AppColors.primaryPink,
                  fontWeight: FontWeight.w800,
                  fontSize: 13)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              '${member['username'] ?? ''}${isMe ? ' (you)' : ''}',
              style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.getTextPrimaryColor(context)),
            ),
            if (isCreatorMember)
              Text('Bill creator',
                  style: TextStyle(
                      fontSize: 11,
                      color: AppColors.getTextSecondaryColor(context))),
          ]),
        ),
        if (amountOwed > 0 && !isCreatorMember)
          Text('$currency ${amountOwed.toStringAsFixed(2)}',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color:
                      isPaid ? Colors.green.shade600 : AppColors.warningRed)),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
              color: isPaid
                  ? Colors.green.withOpacity(0.1)
                  : isCreatorMember
                      ? AppColors.primaryPink.withOpacity(0.1)
                      : Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(6)),
          child: Text(
            isCreatorMember
                ? 'Creator'
                : isPaid
                    ? 'Paid'
                    : 'Pending',
            style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: isPaid
                    ? Colors.green.shade600
                    : isCreatorMember
                        ? AppColors.primaryPink
                        : Colors.orange.shade700),
          ),
        ),
      ]),
    );
  }

  // ── Bottom bar ───────────────────────────────────────────────────────────────

  Widget? _buildBottomBar(bool isOpen, bool alreadyPaid, String currency) {
    if (_isCreator || !isOpen) return null;
    if (alreadyPaid) {
      return Container(
        padding: const EdgeInsets.all(20),
        child: Container(
          width: double.infinity,
          height: 54,
          decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.green.withOpacity(0.3))),
          child: Center(
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(CupertinoIcons.checkmark_circle_fill,
                  color: Colors.green.shade600, size: 20),
              const SizedBox(width: 8),
              Text("You've paid",
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Colors.green.shade600)),
            ]),
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: (_paying || _myTotal <= 0) ? null : _pay,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryPink,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 0,
          ),
          child: _paying
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : Text(
                  _myTotal > 0
                      ? 'Pay $currency ${_myTotal.toStringAsFixed(2)}'
                      : 'Select items to pay',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 16)),
        ),
      ),
    );
  }

// ── Invite dialog ────────────────────────────────────────────────────────────

  void _showInviteDialog() {
    _searchCtrl.clear();
    _searchResults = [];
    _contactMatches = [];
    _otherMatches = [];

    Future<void> loadAndShow() async {
      if (!_contactsLoaded) {
        final contacts = await ContactsService.getContacts();
        if (mounted) {
          _myContacts = contacts;
          _contactsLoaded = true;
        }
      }

      if (!mounted) return;

      final preloaded = _myContacts
          .where((c) =>
              c['id'] != widget.userId &&
              !_members.any((m) => m['user_id'] == c['id']))
          .toList();

      setState(() {
        _searchResults = preloaded;
        _contactMatches = preloaded;
        _otherMatches = [];
      });
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => StatefulBuilder(builder: (ctx, setModalState) {
          // 确保 modal 打开时也拿到最新数据
          if (_searchResults.isEmpty && _contactMatches.isEmpty) {
            final filtered = _myContacts
                .where((c) =>
                    c['id'] != widget.userId &&
                    !_members.any((m) => m['user_id'] == c['id']))
                .toList();
            _contactMatches = filtered;
            _searchResults = filtered;
          }

          return Container(
            height: MediaQuery.of(context).size.height * 0.65,
            decoration: BoxDecoration(
                color: AppColors.getSurfaceColor(context),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24))),
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              top: 24,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Send Bill To',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.getTextPrimaryColor(context))),
                const SizedBox(height: 16),
                TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: 'Search name, phone or email...',
                    prefixIcon: const Icon(CupertinoIcons.search,
                        color: AppColors.primaryPink),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide:
                          const BorderSide(color: AppColors.primaryPink),
                    ),
                  ),
                  onChanged: (q) async {
                    if (q.trim().isEmpty) {
                      final filtered = _myContacts
                          .where((c) =>
                              c['id'] != widget.userId &&
                              !_members.any((m) => m['user_id'] == c['id']))
                          .toList();
                      setModalState(() {
                        _searchResults = filtered;
                        _contactMatches = filtered;
                        _otherMatches = [];
                        _searching = false;
                      });
                      return;
                    }

                    setModalState(() => _searching = true);

                    final localMatches =
                        ContactsService.filterContacts(_myContacts, q)
                            .where((c) =>
                                c['id'] != widget.userId &&
                                !_members.any((m) => m['user_id'] == c['id']))
                            .toList();

                    List<Map<String, dynamic>> remoteResults = [];
                    try {
                      remoteResults = await ApiService.searchUsers(q);
                      remoteResults = remoteResults
                          .where((u) =>
                              u['id'] != widget.userId &&
                              !_members.any((m) => m['user_id'] == u['id']))
                          .toList();
                    } catch (_) {}

                    final contactIds = localMatches.map((c) => c['id']).toSet();
                    final nonContactRemote = remoteResults
                        .where((u) => !contactIds.contains(u['id']))
                        .toList();

                    setModalState(() {
                      _contactMatches = localMatches;
                      _otherMatches = nonContactRemote;
                      _searchResults = [...localMatches, ...nonContactRemote];
                      _searching = false;
                    });
                  },
                ),
                const SizedBox(height: 12),
                if (_searching)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(
                          color: AppColors.primaryPink),
                    ),
                  ),
                Expanded(
                  child: _searchResults.isEmpty && !_searching
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(CupertinoIcons.person_add,
                                  size: 40,
                                  color:
                                      AppColors.getTextSecondaryColor(context)
                                          .withOpacity(0.4)),
                              const SizedBox(height: 12),
                              Text(
                                _searchCtrl.text.isEmpty
                                    ? 'Search to find people'
                                    : 'No results found',
                                style: TextStyle(
                                    color: AppColors.getTextSecondaryColor(
                                        context)),
                              ),
                            ],
                          ),
                        )
                      : ListView(
                          children: [
                            if (_contactMatches.isNotEmpty) ...[
                              Padding(
                                padding:
                                    const EdgeInsets.only(bottom: 6, top: 4),
                                child: Row(children: [
                                  const Icon(CupertinoIcons.person_2_fill,
                                      size: 12, color: AppColors.primaryPink),
                                  const SizedBox(width: 5),
                                  Text('Your Contacts',
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primaryPink,
                                          letterSpacing: 0.5)),
                                ]),
                              ),
                              ..._contactMatches.map((u) =>
                                  _buildInviteUserTile(ctx, u,
                                      isContact: true,
                                      setModalState: setModalState)),
                            ],
                            if (_otherMatches.isNotEmpty) ...[
                              Padding(
                                padding: EdgeInsets.only(
                                    bottom: 6,
                                    top: _contactMatches.isEmpty ? 4 : 14),
                                child: Row(children: [
                                  Icon(CupertinoIcons.globe,
                                      size: 12,
                                      color: AppColors.getTextSecondaryColor(
                                          context)),
                                  const SizedBox(width: 5),
                                  Text('Other Users',
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color:
                                              AppColors.getTextSecondaryColor(
                                                  context),
                                          letterSpacing: 0.5)),
                                ]),
                              ),
                              ..._otherMatches.map((u) => _buildInviteUserTile(
                                  ctx, u,
                                  isContact: false,
                                  setModalState: setModalState)),
                            ],
                          ],
                        ),
                ),
              ],
            ),
          );
        }),
      );
    }

    loadAndShow();
  }

  Widget _buildInviteUserTile(
    BuildContext ctx,
    Map<String, dynamic> u, {
    required bool isContact,
    required StateSetter setModalState,
  }) {
    final nickname = u['nickname'] as String? ?? '';
    final username = u['username'] as String? ?? '';
    final displayName = isContact && nickname.isNotEmpty ? nickname : username;
    final subtitle = isContact && nickname.isNotEmpty
        ? username
        : (u['email'] as String? ?? '');

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      leading: Stack(
        children: [
          CircleAvatar(
            backgroundColor: isContact
                ? AppColors.primaryPink.withOpacity(0.15)
                : Colors.grey.withOpacity(0.12),
            child: Text(
                displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U',
                style: TextStyle(
                    color: isContact
                        ? AppColors.primaryPink
                        : Colors.grey.shade600,
                    fontWeight: FontWeight.w800)),
          ),
          if (isContact)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                    color: AppColors.primaryPink,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: AppColors.getSurfaceColor(context), width: 1.5)),
                child: const Icon(CupertinoIcons.checkmark_alt,
                    size: 8, color: Colors.white),
              ),
            ),
        ],
      ),
      title: Text(displayName,
          style: TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.getTextPrimaryColor(context))),
      subtitle: Text(subtitle,
          style: TextStyle(
              fontSize: 12, color: AppColors.getTextSecondaryColor(context))),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
            color: AppColors.primaryPink.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(CupertinoIcons.paperplane_fill,
              size: 12, color: AppColors.primaryPink),
          const SizedBox(width: 4),
          const Text('Invite',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryPink)),
        ]),
      ),
      onTap: () async {
        Navigator.pop(ctx);
        try {
          await ApiService.inviteToSplitBill(
            billId: widget.billId,
            userId: widget.userId,
            invitedUserId: u['id'],
          );
          await _loadDetail();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('Bill sent to $displayName'),
              backgroundColor: AppColors.primaryPink,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ));
          }
        } catch (e) {
          debugPrint('Send error: $e');
        }
      },
    );
  }

  // ── Small helpers ────────────────────────────────────────────────────────────

  Widget _sectionTitle(String t) => Text(t,
      style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: AppColors.getTextPrimaryColor(context)));

  Widget _summaryRow(String label, String value, {bool isBold = false}) =>
      Padding(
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

  Widget _infoRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: TextStyle(fontSize: 12, color: Colors.blue.shade700)),
            Text(value,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.blue.shade700)),
          ],
        ),
      );
}
