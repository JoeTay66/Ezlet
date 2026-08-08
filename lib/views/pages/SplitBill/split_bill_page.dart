import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/screens/auth/pin_setup_screen.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/services/notification_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/views/pages/SplitBill/create_bill_page.dart';
import 'package:fyptest1/views/pages/SplitBill/split_bill_detail_page.dart';
import 'package:fyptest1/utils/auth_verifier.dart';

class SplitBillPage extends StatefulWidget {
  const SplitBillPage({super.key});

  @override
  State<SplitBillPage> createState() => _SplitBillPageState();
}

class _SplitBillPageState extends State<SplitBillPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int? _userId;
  List<Map<String, dynamic>> _bills = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ── Data ────────────────────────────────────────────────────────────────────

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final session = await SecureStorageService.getUserSession();
      if (session == null) return;
      _userId = session['userId'] as int;
      final bills = await ApiService.getSplitBills(_userId!);
      if (mounted)
        setState(() {
          _bills = bills;
          _loading = false;
        });
    } catch (e) {
      debugPrint('❌ Error loading bills: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── Time ago ────────────────────────────────────────────────────────────────

  String _timeAgo(dynamic rawDate) {
    if (rawDate == null) return '';
    final dt =
        rawDate is DateTime ? rawDate : DateTime.tryParse(rawDate.toString());
    if (dt == null) return '';
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    // Yesterday: same logic as before
    final today = DateTime(now.year, now.month, now.day);
    final dateOnly = DateTime(dt.year, dt.month, dt.day);
    final daysDiff = today.difference(dateOnly).inDays;
    if (daysDiff == 1) return 'Yesterday';
    // Older: show actual date e.g. "Apr 25" or "Apr 25, 2024"
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    final m = months[dt.month - 1];
    final d = dt.day;
    if (dt.year == now.year) return '$m $d';
    return '$m $d, ${dt.year}';
  }

  // ── Filters ─────────────────────────────────────────────────────────────────

  List<Map<String, dynamic>> get _receivedUnpaid => _bills.where((b) {
        if (b['created_by'] == _userId) return false;
        if (b['status'] == 'cancelled') return false;
        return b['my_status'] == 'pending';
      }).toList();

  List<Map<String, dynamic>> get _receivedPaid => _bills.where((b) {
        if (b['created_by'] == _userId) return false;
        if (b['status'] == 'cancelled') return false;
        return b['my_status'] == 'paid' || b['status'] == 'settled';
      }).toList();

  List<Map<String, dynamic>> get _myBills => _bills.where((b) {
        if (b['status'] == 'cancelled') return false;
        return b['created_by'] == _userId;
      }).toList();

  // ── Cancel bill ──────────────────────────────────────────────────────────────

  Future<void> _deleteBill(String billId) async {
    final bill = _myBills.firstWhere(
      (b) => b['bill_id'] == billId,
      orElse: () => {},
    );
    final memberCount = (bill['member_count'] ?? 1) as int;
    final paidCount = (bill['paid_count'] ?? 0) as int;
    final membersPaid = paidCount.clamp(0, memberCount - 1);

    final ok = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.getSurfaceColor(context),
            borderRadius: BorderRadius.circular(24),
          ),
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  CupertinoIcons.delete,
                  color: Color(0xFFDC2626),
                  size: 24,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Cancel this bill?',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'This cannot be undone.',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.getTextSecondaryColor(context),
                ),
              ),
              const SizedBox(height: 18),
              if (membersPaid > 0) ...[
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                  decoration: BoxDecoration(
                    color: AppColors.getBackgroundColor(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.only(top: 5),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF59E0B),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '$membersPaid member${membersPaid > 1 ? 's have' : ' has'} already paid. '
                          'They\'ll be automatically refunded to their personal wallet.',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.6,
                            color: AppColors.getTextSecondaryColor(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
              ] else
                const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Cancel Bill',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.getBackgroundColor(context),
                    foregroundColor: AppColors.getTextSecondaryColor(context),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                            color: AppColors.getDividerColor(context))),
                    elevation: 0,
                  ),
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Keep it',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true) return;

    final hasPIN = await AuthService.hasPINSetup();
    if (!hasPIN) {
      final shouldSetup = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Security Required'),
          content: const Text(
              'Please set up your payment PIN before cancelling a bill.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryPink,
                  foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Set Up PIN'),
            ),
          ],
        ),
      );
      if (shouldSetup == true && mounted) {
        await Navigator.push(
            context, MaterialPageRoute(builder: (_) => const PINSetupScreen()));
      }
      return;
    }

    if (!mounted) return;
    final verified = await verifyIdentity(context);
    if (!verified) return;

    try {
      final result =
          await ApiService.cancelSplitBill(billId: billId, userId: _userId!);
      final refundedCount = result['refundedCount'] as int? ?? 0;

      if (refundedCount > 0) {
        final refunds =
            List<Map<String, dynamic>>.from(result['refunds'] ?? []);
        final billData = _bills.firstWhere(
          (b) => b['bill_id'] == billId,
          orElse: () => {},
        );
        final currency = billData['currency_code'] as String? ?? '';
        final membersList = List<Map<String, dynamic>>.from(
          billData['members_detail'] ?? [],
        );

        for (final r in refunds) {
          final amount = (r['amount'] as num).toDouble();
          final memberId = r['userId'] as int;

          final matched = membersList.firstWhere(
            (m) => m['user_id'] == memberId,
            orElse: () => {'username': 'Member'},
          );
          final memberName = matched['username'] as String? ?? 'Member';

          await NotificationService.showRefundSentNotification(
            currency: currency,
            amount: amount,
            memberName: memberName,
          );
        }
      }
      if (mounted && refundedCount > 0) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              'Bill cancelled. $refundedCount member${refundedCount > 1 ? 's' : ''} refunded.'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          duration: const Duration(seconds: 4),
        ));
      }
      _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString()), backgroundColor: Colors.red));
      }
    }
  }

  // ── Scaffold ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final unpaidCount = _receivedUnpaid.length;

    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text('Split Bill',
            style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.getTextPrimaryColor(context))),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: ElevatedButton(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => CreateBillPage(userId: _userId ?? 0)),
                );
                if (result == true) _loadData();
              },
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ).copyWith(
                elevation: ButtonStyleButton.allOrNull(0.0),
              ),
              child: Ink(
                decoration: BoxDecoration(
                  gradient: AppColors.primaryPinkGradient,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Container(
                  constraints:
                      const BoxConstraints(minWidth: 80, minHeight: 32),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(CupertinoIcons.add, color: Colors.white, size: 16),
                      SizedBox(width: 4),
                      Text(
                        'New',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primaryPink,
          labelColor: AppColors.primaryPink,
          unselectedLabelColor: AppColors.getTextSecondaryColor(context),
          labelStyle:
              const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          tabs: [
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Unpaid'),
                  if (unpaidCount > 0) ...[
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                          color: AppColors.warningRed,
                          borderRadius: BorderRadius.circular(10)),
                      child: Text('$unpaidCount',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700)),
                    ),
                  ],
                ],
              ),
            ),
            const Tab(text: 'Paid'),
            const Tab(text: 'My Bills'),
          ],
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryPink))
          : TabBarView(
              controller: _tabController,
              children: [
                _buildReceivedList(_receivedUnpaid, isPaid: false),
                _buildReceivedList(_receivedPaid, isPaid: true),
                _buildMyBillsList(),
              ],
            ),
    );
  }
  // ── Received bills (Unpaid / Paid) ──────────────────────────────────────────

  Widget _buildReceivedList(List<Map<String, dynamic>> bills,
      {required bool isPaid}) {
    if (bills.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primaryPink,
        onRefresh: _loadData,
        child: ListView(children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.25),
          Center(
            child: Column(children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                    color: AppColors.primaryPink.withOpacity(0.1),
                    shape: BoxShape.circle),
                child: Icon(
                  isPaid
                      ? CupertinoIcons.checkmark_circle_fill
                      : CupertinoIcons.doc_text_fill,
                  size: 36,
                  color: AppColors.primaryPink,
                ),
              ),
              const SizedBox(height: 16),
              Text(isPaid ? 'No paid bills' : 'No unpaid bills',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.getTextPrimaryColor(context))),
              const SizedBox(height: 6),
              Text(
                isPaid
                    ? 'Bills you\'ve paid will appear here'
                    : 'You\'re all settled up!',
                style: TextStyle(
                    fontSize: 13,
                    color: AppColors.getTextSecondaryColor(context)),
              ),
            ]),
          ),
        ]),
      );
    }

    return RefreshIndicator(
      color: AppColors.primaryPink,
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: bills.length,
        itemBuilder: (context, i) =>
            _buildReceivedCard(bills[i], isPaid: isPaid),
      ),
    );
  }

  Widget _buildReceivedCard(Map<String, dynamic> bill, {required bool isPaid}) {
    final amountOwed = double.tryParse(bill['my_amount_owed'].toString()) ?? 0;
    final currency = bill['currency_code'] ?? '';
    final creatorName = bill['creator_username'] ?? '';
    final timeLabel = isPaid
        ? _timeAgo(bill['paid_at'] ?? bill['created_at'])
        : _timeAgo(bill['created_at']);

    // Colour tokens
    final Color borderColor = isPaid
        ? const Color(0xFF97C459).withOpacity(0.6)
        : const Color(0xFFF09595).withOpacity(0.7);
    final Color iconBg =
        isPaid ? const Color(0xFFEAF3DE) : const Color(0xFFFCEBEB);
    final Color iconColor =
        isPaid ? const Color(0xFF3B6D11) : const Color(0xFFE24B4A);
    final Color chipBg = iconBg;
    final Color chipText = iconColor;
    final Color amountColor =
        isPaid ? const Color(0xFF3B6D11) : const Color(0xFFE24B4A);

    return GestureDetector(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                SplitBillDetailPage(billId: bill['bill_id'], userId: _userId!),
          ),
        );
        _loadData();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.getCardColor(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor, width: 0.5),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // ── Top: icon + title + chip ──────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Row(children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                    color: iconBg, borderRadius: BorderRadius.circular(12)),
                child: Icon(
                  isPaid
                      ? CupertinoIcons.checkmark_circle_fill
                      : CupertinoIcons.doc_text_fill,
                  color: iconColor,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bill['title'] ?? 'Bill',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.getTextPrimaryColor(context)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'from $creatorName',
                        style: TextStyle(
                            fontSize: 12,
                            color: AppColors.getTextSecondaryColor(context)),
                      ),
                    ]),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    color: chipBg, borderRadius: BorderRadius.circular(20)),
                child: Text(
                  isPaid ? 'Paid' : 'Unpaid',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: chipText),
                ),
              ),
            ]),
          ),

          // ── Divider ────────────────────────────────────────────────────────
          Divider(
              height: 1,
              thickness: 0.5,
              color: AppColors.getDividerColor(context)),

          // ── Bottom: amount + time pill + chevron ──────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Amount
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    isPaid ? 'You paid' : 'You owe',
                    style: TextStyle(
                        fontSize: 11,
                        color: AppColors.getTextSecondaryColor(context)),
                  ),
                  const SizedBox(height: 3),
                  amountOwed > 0
                      ? Text(
                          '$currency ${amountOwed.toStringAsFixed(2)}',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: amountColor),
                        )
                      : Text(
                          'Pending selection',
                          style: TextStyle(
                              fontSize: 13,
                              fontStyle: FontStyle.italic,
                              color: AppColors.getTextSecondaryColor(context)),
                        ),
                ]),

                // Time pill + chevron
                Row(children: [
                  if (timeLabel.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.getSurfaceColor(context),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(children: [
                        Icon(CupertinoIcons.clock,
                            size: 11,
                            color: AppColors.getTextSecondaryColor(context)),
                        const SizedBox(width: 4),
                        Text(timeLabel,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color:
                                    AppColors.getTextSecondaryColor(context))),
                      ]),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Icon(CupertinoIcons.chevron_right,
                      color: AppColors.primaryPink, size: 20),
                ]),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // MY BILLS — redesigned
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildMyBillsList() {
    if (_myBills.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primaryPink,
        onRefresh: _loadData,
        child: ListView(children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.25),
          Center(
            child: Column(children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                    color: AppColors.primaryPink.withOpacity(0.1),
                    shape: BoxShape.circle),
                child: const Icon(CupertinoIcons.paperplane,
                    size: 36, color: AppColors.primaryPink),
              ),
              const SizedBox(height: 16),
              Text('No bills sent yet',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.getTextPrimaryColor(context))),
              const SizedBox(height: 6),
              Text('Bills you create will appear here',
                  style: TextStyle(
                      fontSize: 13,
                      color: AppColors.getTextSecondaryColor(context))),
            ]),
          ),
        ]),
      );
    }

    final openBills = _myBills.where((b) => b['status'] == 'open').toList();
    final settledBills =
        _myBills.where((b) => b['status'] == 'settled').toList();

    return RefreshIndicator(
      color: AppColors.primaryPink,
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          if (openBills.isNotEmpty) ...[
            _sectionLabel('Open'),
            ...openBills.map(_buildMyBillCard),
            const SizedBox(height: 8),
          ],
          if (settledBills.isNotEmpty) ...[
            _sectionLabel('Settled'),
            ...settledBills.map(_buildMyBillCard),
          ],
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10, left: 2),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppColors.getTextSecondaryColor(context)),
        ),
      );

  Widget _buildMyBillCard(Map<String, dynamic> bill) {
    final status = bill['status'] ?? 'open';
    final total = double.tryParse(bill['total_amount'].toString()) ?? 0;
    final currency = bill['currency_code'] ?? '';
    final memberCount = (bill['member_count'] ?? 1) as int;
    final paidCount = (bill['paid_count'] ?? 0) as int;

    // Exclude creator from receiver counts
    final receiverCount = (memberCount - 1).clamp(0, 999);
    final receiverPaid = paidCount.clamp(0, receiverCount);

    final isSettled = status == 'settled';

    // ── Collected / Pending calculation ──────────────────────────────────────
    // Formula:
    //   creatorShare = what the owner ate (their own items)
    //   toCollect    = total - creatorShare
    //   collected    = SUM of amount_owed for members who PAID
    //   pending      = toCollect - collected
    //
    // Priority:
    //   1. Backend fields: creator_amount_owed + collected_amount
    //   2. members_detail: derive both values from per-member rows
    //   3. Equal-split estimate

    final membersList =
        List<Map<String, dynamic>>.from(bill['members_detail'] ?? []);

    double collected;
    double pending;
    double creatorShare;
    double toCollect;

    final backendCreatorShare =
        double.tryParse(bill['creator_amount_owed']?.toString() ?? '');
    final backendCollected =
        double.tryParse(bill['collected_amount']?.toString() ?? '');

    if (backendCreatorShare != null && backendCollected != null) {
      // ── Priority 1: backend pre-computed ─────────────────────────────────
      creatorShare = backendCreatorShare;
      collected = backendCollected;
    } else if (membersList.isNotEmpty) {
      // ── Priority 2: derive from members_detail ────────────────────────────
      // members_detail excludes creator, so:
      //   SUM(all non-creator amount_owed) = what members owe in total
      //   creatorShare = total - that sum
      double sumMembersOwed = 0;
      double sumPaid = 0;
      for (final m in membersList) {
        final amt = double.tryParse(m['amount_owed'].toString()) ?? 0;
        final st = (m['status'] as String?) ?? 'pending';
        sumMembersOwed += amt;
        if (st == 'paid') sumPaid += amt;
      }
      creatorShare = (total - sumMembersOwed).clamp(0.0, total);
      collected = sumPaid;
    } else {
      // ── Priority 3: equal-split estimate ─────────────────────────────────
      creatorShare = memberCount > 0 ? total / memberCount : 0.0;
      collected =
          receiverCount > 0 ? (total / memberCount) * receiverPaid : 0.0;
    }

    toCollect = (total - creatorShare).clamp(0.0, total);
    pending = (toCollect - collected).clamp(0.0, toCollect);

    // Progress bar: fraction of receivers who have paid
    // (count-based, not money-based, so 0-amount items don't break it)
    final progress = receiverCount > 0
        ? (receiverPaid / receiverCount).clamp(0.0, 1.0)
        : 1.0;

    // Accent colours
    final Color accentColor =
        isSettled ? const Color(0xFF16A34A) : AppColors.primaryPink;
    final Color accentBg =
        isSettled ? const Color(0xFFEDFAF3) : const Color(0xFFFFF0F5);

    // Time label
    final timeLabel = _timeAgo(
      isSettled && bill['settled_at'] != null
          ? bill['settled_at']
          : bill['created_at'],
    );

    // Member avatars — exclude owner, show only non-creator members (up to 3)
    // members_detail excludes creator already (see SQL patch).
    // member_usernames includes everyone, so we derive from members_detail if available.
    final membersDetail =
        List<Map<String, dynamic>>.from(bill['members_detail'] ?? []);
    final List memberNames;
    if (membersDetail.isNotEmpty) {
      // Already excludes creator (SQL WHERE user_id != created_by)
      memberNames = membersDetail
          .map((m) => m['username'] ?? '')
          .where((n) => (n as String).isNotEmpty)
          .toList();
    } else {
      // Fallback: use member_usernames but skip index 0 (creator is first)
      final allNames = (bill['member_usernames'] as List? ?? []);
      memberNames = allNames.length > 1 ? allNames.sublist(1) : allNames;
    }
    final shownMembers = memberNames.take(3).toList();
    final extraCount = (memberNames.length - 3).clamp(0, 999);

    return GestureDetector(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                SplitBillDetailPage(billId: bill['bill_id'], userId: _userId!),
          ),
        );
        _loadData();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.getCardColor(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSettled
                ? const Color(0xFF16A34A).withOpacity(0.2)
                : AppColors.getDividerColor(context),
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // ── Header ─────────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(children: [
              // Icon
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: accentBg, borderRadius: BorderRadius.circular(10)),
                child: Icon(
                  isSettled
                      ? CupertinoIcons.checkmark_circle_fill
                      : CupertinoIcons.paperplane,
                  color: accentColor,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              // Title + time ago
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bill['title'] ?? 'Bill',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.getTextPrimaryColor(context)),
                      ),
                      const SizedBox(height: 3),
                      Row(children: [
                        Icon(CupertinoIcons.clock,
                            size: 11,
                            color: AppColors.getTextSecondaryColor(context)),
                        const SizedBox(width: 4),
                        Text(timeLabel,
                            style: TextStyle(
                                fontSize: 11,
                                color:
                                    AppColors.getTextSecondaryColor(context))),
                      ]),
                    ]),
              ),
              // Status chip
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                    color: accentBg, borderRadius: BorderRadius.circular(20)),
                child: Text(
                  isSettled ? 'Settled' : 'Open',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: accentColor),
                ),
              ),
            ]),
          ),

          // ── Divider ────────────────────────────────────────────────────────
          Divider(
              height: 1,
              thickness: 0.5,
              color: AppColors.getDividerColor(context)),

          // ── Stats: To Collect / Collected / Pending ──────────────────────
          IntrinsicHeight(
            child: Row(children: [
              // To Collect
              Expanded(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('To Collect',
                            style: TextStyle(
                                fontSize: 11,
                                color:
                                    AppColors.getTextSecondaryColor(context))),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '$currency ${(collected + pending).toStringAsFixed(2)}',
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.getTextPrimaryColor(context)),
                          ),
                        ),
                      ]),
                ),
              ),
              VerticalDivider(
                  width: 1,
                  thickness: 0.5,
                  color: AppColors.getDividerColor(context)),
              // Collected
              Expanded(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text('Collected',
                            style: TextStyle(
                                fontSize: 11,
                                color:
                                    AppColors.getTextSecondaryColor(context))),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.center,
                          child: Text(
                            '$currency ${collected.toStringAsFixed(2)}',
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF16A34A)),
                          ),
                        ),
                      ]),
                ),
              ),
              VerticalDivider(
                  width: 1,
                  thickness: 0.5,
                  color: AppColors.getDividerColor(context)),
              // Pending
              Expanded(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('Pending',
                            style: TextStyle(
                                fontSize: 11,
                                color:
                                    AppColors.getTextSecondaryColor(context))),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            '$currency ${pending.toStringAsFixed(2)}',
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: pending > 0
                                    ? AppColors.warningRed
                                    : AppColors.getTextSecondaryColor(context)),
                          ),
                        ),
                      ]),
                ),
              ),
            ]),
          ),

          // ── Progress bar ───────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: AppColors.getDividerColor(context),
                valueColor: AlwaysStoppedAnimation<Color>(accentColor),
              ),
            ),
          ),

          // ── Footer: avatars + paid count + actions ─────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Stacked avatars + X/X paid
                Row(children: [
                  if (shownMembers.isNotEmpty)
                    SizedBox(
                      width: shownMembers.length * 18.0 +
                          (extraCount > 0 ? 22.0 : 8.0),
                      height: 24,
                      child: Stack(children: [
                        ...shownMembers.asMap().entries.map((e) {
                          final colors = _avatarColors(e.key);
                          return Positioned(
                            left: e.key * 18.0,
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: colors[0],
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: AppColors.getCardColor(context),
                                    width: 1.5),
                              ),
                              child: Center(
                                child: Text(
                                  _initials(e.value.toString()),
                                  style: TextStyle(
                                      fontSize: 8,
                                      fontWeight: FontWeight.w700,
                                      color: colors[1]),
                                ),
                              ),
                            ),
                          );
                        }),
                        if (extraCount > 0)
                          Positioned(
                            left: shownMembers.length * 18.0,
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: AppColors.getSurfaceColor(context),
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: AppColors.getCardColor(context),
                                    width: 1.5),
                              ),
                              child: Center(
                                child: Text('+$extraCount',
                                    style: TextStyle(
                                        fontSize: 7,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.getTextSecondaryColor(
                                            context))),
                              ),
                            ),
                          ),
                      ]),
                    ),
                  const SizedBox(width: 8),
                  Text(
                    receiverCount > 0
                        ? '$receiverPaid/$receiverCount paid'
                        : 'No members yet',
                    style: TextStyle(
                        fontSize: 12,
                        color: AppColors.getTextSecondaryColor(context)),
                  ),
                ]),

                // Delete + chevron
                Row(children: [
                  if (status == 'open') ...[
                    GestureDetector(
                      onTap: () => _deleteBill(bill['bill_id']),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                            color: AppColors.warningRed.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(9)),
                        child: const Icon(CupertinoIcons.delete,
                            color: AppColors.warningRed, size: 15),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                        color: AppColors.primaryPink.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(9)),
                    child: const Icon(CupertinoIcons.chevron_right,
                        color: AppColors.primaryPink, size: 15),
                  ),
                ]),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────────

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.substring(0, name.length.clamp(0, 2)).toUpperCase();
  }

  List<Color> _avatarColors(int index) {
    const palette = [
      [Color(0xFFFBEAF0), Color(0xFF993556)],
      [Color(0xFFE6F1FB), Color(0xFF185FA5)],
      [Color(0xFFEAF3DE), Color(0xFF3B6D11)],
      [Color(0xFFFAEEDA), Color(0xFF854F0B)],
      [Color(0xFFEEEDFE), Color(0xFF534AB7)],
    ];
    return palette[index % palette.length];
  }
}
