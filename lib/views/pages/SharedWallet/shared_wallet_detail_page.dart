import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/views/pages/SharedWallet/pay_shared_wallet.dart';
import 'package:fyptest1/views/pages/SharedWallet/topup_shared_wallet_page.dart';
import 'package:fyptest1/views/pages/SharedWallet/close_shared_wallet_page.dart';
import 'package:fyptest1/views/pages/SharedWallet/shared_wallet_tx_detail_page.dart';
import 'package:fyptest1/views/pages/SharedWallet/shared_wallet_limit_screen.dart';
import 'package:fyptest1/services/contacts_service.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'dart:math';
import 'package:fyptest1/utils/auth_verifier.dart';

class SharedWalletDetailPage extends StatefulWidget {
  final String walletId;
  final int userId;
  const SharedWalletDetailPage(
      {super.key, required this.walletId, required this.userId});

  @override
  State<SharedWalletDetailPage> createState() => _SharedWalletDetailPageState();
}

class _SharedWalletDetailPageState extends State<SharedWalletDetailPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Map<String, dynamic>? _wallet;
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _transactions = [];
  bool _loading = true;
  bool _isOwner = false;
  bool _showAllMembers = false;
  Map<String, dynamic>? _closeRequest;

  // ── TRANSACTIONS TAB FILTER STATE ─────────────────────────────────────────
  String _txDateFilter = 'Last 30 Days';
  DateTime? _txCustomStart;
  DateTime? _txCustomEnd;
  Set<String> _txTypeFilter = {};
  String? _txMemberFilter;
  String _txSearchQuery = '';
  final TextEditingController _txSearchCtrl = TextEditingController();

  static const _txDatePresets = [
    'Today',
    'Yesterday',
    'Last 7 Days',
    'Last 30 Days',
    'Last 90 Days',
    'Last 1 Year',
  ];
  static const _txTypeOptions = ['Top-up', 'Expense'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadDetail();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _txSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDetail() async {
    setState(() => _loading = true);
    try {
      final data = await ApiService.getSharedWalletDetail(
          widget.walletId, widget.userId);
      if (mounted) {
        setState(() {
          _wallet = data['wallet'];
          _members = List<Map<String, dynamic>>.from(data['members'] ?? []);
          _transactions =
              List<Map<String, dynamic>>.from(data['transactions'] ?? []);
          _isOwner = _members.any(
              (m) => m['user_id'] == widget.userId && m['role'] == 'owner');
          _loading = false;
        });
      }
      try {
        final cr =
            await ApiService.getCloseRequest(widget.walletId, widget.userId);
        if (mounted) {
          setState(() => _closeRequest = cr['hasRequest'] == true ? cr : null);
        }
      } catch (_) {
        if (mounted) setState(() => _closeRequest = null);
      }
    } catch (e) {
      debugPrint('Error loading wallet detail: $e');
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── DATE RANGE HELPERS ────────────────────────────────────────────────────

  (DateTime, DateTime) _rangeForPreset(String preset,
      {DateTime? customS, DateTime? customE}) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
    switch (preset) {
      case 'Today':
        return (todayStart, todayEnd);
      case 'Yesterday':
        final y = todayStart.subtract(const Duration(days: 1));
        return (y, DateTime(y.year, y.month, y.day, 23, 59, 59));
      case 'Last 7 Days':
        return (todayStart.subtract(const Duration(days: 6)), todayEnd);
      case 'Last 30 Days':
        return (todayStart.subtract(const Duration(days: 29)), todayEnd);
      case 'Last 90 Days':
        return (todayStart.subtract(const Duration(days: 89)), todayEnd);
      case 'Last 1 Year':
        return (todayStart.subtract(const Duration(days: 364)), todayEnd);
      case 'Custom':
        if (customS != null && customE != null) {
          return (
            DateTime(customS.year, customS.month, customS.day),
            DateTime(customE.year, customE.month, customE.day, 23, 59, 59),
          );
        }
        return (todayStart.subtract(const Duration(days: 29)), todayEnd);
      default:
        return (todayStart.subtract(const Duration(days: 29)), todayEnd);
    }
  }

  (DateTime, DateTime) get _txDateRange => _rangeForPreset(_txDateFilter,
      customS: _txCustomStart, customE: _txCustomEnd);

  String _compactDate(DateTime dt) {
    const m = [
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
    return '${dt.day} ${m[dt.month - 1]} ${dt.year.toString().substring(2)}';
  }

  String get _txDateButtonLabel {
    final (s, e) = _txDateRange;
    return '${_compactDate(s)} – ${_compactDate(e)}';
  }

  // ── FILTERED TRANSACTIONS ─────────────────────────────────────────────────

  List<Map<String, dynamic>> get _filteredTx {
    var list = _transactions;
    final (start, end) = _txDateRange;

    list = list.where((tx) {
      try {
        final dt = tx['created_at'] is DateTime
            ? (tx['created_at'] as DateTime).toLocal()
            : DateTime.parse(tx['created_at'].toString()).toLocal();
        return !dt.isBefore(start) && !dt.isAfter(end);
      } catch (_) {
        return false;
      }
    }).toList();

    // Multi-select type filter
    if (_txTypeFilter.isNotEmpty) {
      list = list.where((tx) {
        final type = (tx['type'] ?? '').toString().toLowerCase();
        final isTopup = type == 'topup';
        if (_txTypeFilter.contains('Top-up') && isTopup) return true;
        if (_txTypeFilter.contains('Expense') && !isTopup) return true;
        return false;
      }).toList();
    }

    // Member filter
    if (_txMemberFilter != null) {
      list = list.where((tx) {
        final user = (tx['username'] ?? '').toString();
        return user == _txMemberFilter;
      }).toList();
    }

    if (_txSearchQuery.isNotEmpty) {
      final q = _txSearchQuery.toLowerCase();
      list = list.where((tx) {
        final desc = (tx['description'] ?? '').toString().toLowerCase();
        final user = (tx['username'] ?? '').toString().toLowerCase();
        return desc.contains(q) || user.contains(q);
      }).toList();
    }

    return list;
  }
  // ── GROUP BY DATE ─────────────────────────────────────────────────────────

  Map<String, List<Map<String, dynamic>>> _groupTxByDate(
      List<Map<String, dynamic>> txs) {
    final grouped = <String, List<Map<String, dynamic>>>{};
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    for (final tx in txs) {
      try {
        final dt = tx['created_at'] is DateTime
            ? (tx['created_at'] as DateTime).toLocal()
            : DateTime.parse(tx['created_at'].toString()).toLocal();
        final d = DateTime(dt.year, dt.month, dt.day);
        String label;
        if (d == today)
          label = 'Today';
        else if (d == yesterday)
          label = 'Yesterday';
        else
          label = _shortDate(dt);
        grouped.putIfAbsent(label, () => []).add(tx);
      } catch (_) {
        grouped.putIfAbsent('Other', () => []).add(tx);
      }
    }
    return grouped;
  }

  String _shortDate(DateTime dt) {
    const m = [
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
    return '${dt.day} ${m[dt.month - 1]} ${dt.year}';
  }

  // ── DATE SHEET ────────────────────────────────────────────────────────────

  void _showTxDateSheet() {
    String sheetPreset = _txDateFilter;
    final (initS, initE) = _rangeForPreset(_txDateFilter,
        customS: _txCustomStart, customE: _txCustomEnd);
    DateTime sheetStart = _txCustomStart ?? initS;
    DateTime sheetEnd = _txCustomEnd ?? initE;
    DateTime? calPickStart;
    DateTime? calPickEnd;
    if (_txDateFilter == 'Custom') {
      calPickStart = _txCustomStart;
      calPickEnd = _txCustomEnd;
    }
    DateTime calMonth = sheetStart;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          void applyPreset(String p) {
            final (s, e) = _rangeForPreset(p);
            setS(() {
              sheetPreset = p;
              sheetStart = s;
              sheetEnd = e;
              calPickStart = null;
              calPickEnd = null;
              calMonth = s;
            });
            setState(() {
              _txDateFilter = p;
              _txCustomStart = null;
              _txCustomEnd = null;
            });
          }

          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.82,
              decoration: BoxDecoration(
                color: AppColors.getSurfaceColor(context),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: Column(children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.getDividerColor(context),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Date Range',
                            style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppColors.getTextPrimaryColor(context))),
                        GestureDetector(
                          onTap: () => Navigator.pop(ctx),
                          child: Icon(CupertinoIcons.xmark_circle_fill,
                              color: AppColors.getTextSecondaryColor(context),
                              size: 24),
                        ),
                      ],
                    ),
                  ]),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GridView.count(
                          crossAxisCount: 3,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 3.2,
                          children: _txDatePresets.map((p) {
                            final sel = sheetPreset == p;
                            return GestureDetector(
                              onTap: () => applyPreset(p),
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: sel
                                      ? AppColors.primaryPink.withOpacity(0.12)
                                      : AppColors.getCardColor(context),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: sel
                                        ? AppColors.primaryPink
                                        : AppColors.getDividerColor(context),
                                    width: sel ? 1.5 : 1,
                                  ),
                                ),
                                child: Text(p,
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: sel
                                            ? AppColors.primaryPink
                                            : AppColors.getTextSecondaryColor(
                                                context))),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 20),
                        Divider(
                            color: AppColors.getDividerColor(context),
                            height: 0),
                        const SizedBox(height: 16),
                        Text('Custom date range',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.getTextPrimaryColor(context))),
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              decoration: BoxDecoration(
                                color: (calPickStart != null ||
                                        sheetPreset == 'Custom')
                                    ? AppColors.primaryPink.withOpacity(0.10)
                                    : AppColors.getCardColor(context),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: (calPickStart != null ||
                                          sheetPreset == 'Custom')
                                      ? AppColors.primaryPink.withOpacity(0.5)
                                      : AppColors.getDividerColor(context),
                                ),
                              ),
                              child: Text(
                                _compactDate(calPickStart ?? sheetStart),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primaryPink),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text('–',
                                style: TextStyle(
                                    color: AppColors.getTextSecondaryColor(
                                        context),
                                    fontSize: 16)),
                          ),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              decoration: BoxDecoration(
                                color: calPickEnd != null
                                    ? AppColors.primaryPink.withOpacity(0.10)
                                    : AppColors.getCardColor(context),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: calPickEnd != null
                                      ? AppColors.primaryPink.withOpacity(0.5)
                                      : AppColors.getDividerColor(context),
                                ),
                              ),
                              child: Text(
                                calPickEnd != null
                                    ? _compactDate(calPickEnd!)
                                    : _compactDate(sheetEnd),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: calPickEnd != null
                                        ? AppColors.primaryPink
                                        : AppColors.getTextSecondaryColor(
                                            context)),
                              ),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 14),
                        _buildInlineCalendar(
                          calMonth: calMonth,
                          rangeStart: calPickStart ?? sheetStart,
                          rangeEnd: calPickEnd ?? sheetEnd,
                          onMonthChanged: (m) => setS(() => calMonth = m),
                          onDayTapped: (day) {
                            setS(() {
                              sheetPreset = 'Custom';
                              if (calPickStart == null ||
                                  (calPickStart != null &&
                                      calPickEnd != null)) {
                                calPickStart = day;
                                calPickEnd = null;
                              } else {
                                if (day.isBefore(calPickStart!)) {
                                  calPickEnd = calPickStart;
                                  calPickStart = day;
                                } else {
                                  calPickEnd = day;
                                }
                                if (calPickEnd != null) {
                                  sheetStart = calPickStart!;
                                  sheetEnd = calPickEnd!;
                                  setState(() {
                                    _txDateFilter = 'Custom';
                                    _txCustomStart = calPickStart;
                                    _txCustomEnd = calPickEnd;
                                  });
                                }
                              }
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInlineCalendar({
    required DateTime calMonth,
    required DateTime rangeStart,
    required DateTime? rangeEnd,
    required ValueChanged<DateTime> onMonthChanged,
    required ValueChanged<DateTime> onDayTapped,
  }) {
    final now = DateTime.now();
    final daysInMonth = DateTime(calMonth.year, calMonth.month + 1, 0).day;
    final startWeekday = DateTime(calMonth.year, calMonth.month, 1).weekday % 7;

    const weekdays = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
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

    final cells = <Widget>[];
    for (int i = 0; i < startWeekday; i++) cells.add(const SizedBox());

    for (int d = 1; d <= daysInMonth; d++) {
      final day = DateTime(calMonth.year, calMonth.month, d);
      final isFuture = day.isAfter(DateTime(now.year, now.month, now.day));
      final isToday =
          day.year == now.year && day.month == now.month && day.day == now.day;
      final isStart = day.year == rangeStart.year &&
          day.month == rangeStart.month &&
          day.day == rangeStart.day;
      final isEnd = rangeEnd != null &&
          day.year == rangeEnd.year &&
          day.month == rangeEnd.month &&
          day.day == rangeEnd.day;
      final inRange =
          rangeEnd != null && day.isAfter(rangeStart) && day.isBefore(rangeEnd);

      Color bg = Colors.transparent;
      Color fg = isFuture
          ? AppColors.getTextSecondaryColor(context).withOpacity(0.25)
          : AppColors.getTextPrimaryColor(context);
      FontWeight fw = FontWeight.normal;

      if (isStart || isEnd) {
        bg = AppColors.primaryPink;
        fg = Colors.white;
        fw = FontWeight.w700;
      } else if (inRange) {
        bg = AppColors.primaryPink.withOpacity(0.12);
        fg = AppColors.primaryPink;
      } else if (isToday) {
        fg = AppColors.primaryPink;
        fw = FontWeight.w700;
      }

      cells.add(GestureDetector(
        onTap: isFuture ? null : () => onDayTapped(day),
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: Center(
              child: Text('$d',
                  style: TextStyle(fontSize: 13, fontWeight: fw, color: fg))),
        ),
      ));
    }

    final canGoNext =
        !(calMonth.year == now.year && calMonth.month == now.month);

    return Column(children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: Icon(CupertinoIcons.chevron_left,
                size: 16, color: AppColors.getTextSecondaryColor(context)),
            onPressed: () =>
                onMonthChanged(DateTime(calMonth.year, calMonth.month - 1)),
          ),
          Text('${months[calMonth.month - 1]} ${calMonth.year}',
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.getTextPrimaryColor(context))),
          IconButton(
            icon: Icon(CupertinoIcons.chevron_right,
                size: 16,
                color: canGoNext
                    ? AppColors.getTextSecondaryColor(context)
                    : AppColors.getTextSecondaryColor(context)
                        .withOpacity(0.25)),
            onPressed: canGoNext
                ? () =>
                    onMonthChanged(DateTime(calMonth.year, calMonth.month + 1))
                : null,
          ),
        ],
      ),
      GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 1,
        children: weekdays
            .map((w) => Center(
                  child: Text(w,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.getTextSecondaryColor(context))),
                ))
            .toList(),
      ),
      GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: 1,
        children: cells,
      ),
    ]);
  }

  // ── TYPE FILTER SHEET ─────────────────────────────────────────────────────

  void _showTxTypeSheet() {
    // Snapshot current selections for the sheet
    Set<String> sheetTypeFilter = Set.from(_txTypeFilter);
    String? sheetMemberFilter = _txMemberFilter;

    // Collect unique member usernames from transactions
    final memberNames = _transactions
        .map((tx) => (tx['username'] ?? '').toString())
        .where((u) => u.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Container(
          decoration: BoxDecoration(
            color: AppColors.getSurfaceColor(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 14,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 32,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: AppColors.getDividerColor(context),
                      borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Filters',
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.getTextPrimaryColor(context))),
                  Row(children: [
                    if (sheetTypeFilter.isNotEmpty || sheetMemberFilter != null)
                      GestureDetector(
                        onTap: () {
                          setS(() {
                            sheetTypeFilter = {};
                            sheetMemberFilter = null;
                          });
                          setState(() {
                            _txTypeFilter = {};
                            _txMemberFilter = null;
                          });
                        },
                        child: Text('Clear all',
                            style: TextStyle(
                                fontSize: 13,
                                color: AppColors.primaryPink,
                                fontWeight: FontWeight.w600)),
                      ),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: () => Navigator.pop(ctx),
                      child: Icon(CupertinoIcons.xmark_circle_fill,
                          color: AppColors.getTextSecondaryColor(context),
                          size: 24),
                    ),
                  ]),
                ],
              ),
              const SizedBox(height: 20),

              // ── Transaction Type ───────────────────────────────────────
              Text('Transaction Type',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.getTextSecondaryColor(context))),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _txTypeOptions.map((f) {
                  final sel = sheetTypeFilter.contains(f);
                  return GestureDetector(
                    onTap: () {
                      setS(() {
                        if (sel) {
                          sheetTypeFilter.remove(f);
                        } else {
                          sheetTypeFilter.add(f);
                        }
                      });
                      setState(() {
                        if (_txTypeFilter.contains(f)) {
                          _txTypeFilter.remove(f);
                        } else {
                          _txTypeFilter.add(f);
                        }
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 9),
                      decoration: BoxDecoration(
                        color: sel ? AppColors.primaryPink : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: sel
                              ? AppColors.primaryPink
                              : AppColors.getTextSecondaryColor(context)
                                  .withOpacity(0.4),
                          width: 1.2,
                        ),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (sel) ...[
                          const Icon(CupertinoIcons.checkmark_alt,
                              size: 13, color: Colors.white),
                          const SizedBox(width: 5),
                        ],
                        Text(f,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: sel
                                    ? Colors.white
                                    : AppColors.getTextSecondaryColor(
                                        context))),
                      ]),
                    ),
                  );
                }).toList(),
              ),

              if (memberNames.isNotEmpty) ...[
                const SizedBox(height: 20),
                Divider(color: AppColors.getDividerColor(context), height: 0),
                const SizedBox(height: 16),

                // ── Member Filter ──────────────────────────────────────────
                Text('Member',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.getTextSecondaryColor(context))),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    // "All" chip
                    GestureDetector(
                      onTap: () {
                        setS(() => sheetMemberFilter = null);
                        setState(() => _txMemberFilter = null);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 9),
                        decoration: BoxDecoration(
                          color: sheetMemberFilter == null
                              ? AppColors.primaryPink
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: sheetMemberFilter == null
                                ? AppColors.primaryPink
                                : AppColors.getTextSecondaryColor(context)
                                    .withOpacity(0.4),
                            width: 1.2,
                          ),
                        ),
                        child: Text('All',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: sheetMemberFilter == null
                                    ? Colors.white
                                    : AppColors.getTextSecondaryColor(
                                        context))),
                      ),
                    ),
                    ...memberNames.map((name) {
                      final sel = sheetMemberFilter == name;
                      return GestureDetector(
                        onTap: () {
                          setS(() => sheetMemberFilter = sel ? null : name);
                          setState(() => _txMemberFilter = sel ? null : name);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 9),
                          decoration: BoxDecoration(
                            color: sel
                                ? AppColors.primaryPink
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: sel
                                  ? AppColors.primaryPink
                                  : AppColors.getTextSecondaryColor(context)
                                      .withOpacity(0.4),
                              width: 1.2,
                            ),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: sel
                                    ? Colors.white.withOpacity(0.3)
                                    : AppColors.primaryPink.withOpacity(0.15),
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(name[0].toUpperCase(),
                                    style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: sel
                                            ? Colors.white
                                            : AppColors.primaryPink)),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(name,
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: sel
                                        ? Colors.white
                                        : AppColors.getTextSecondaryColor(
                                            context))),
                          ]),
                        ),
                      );
                    }),
                  ],
                ),
              ],
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  } // ══════════════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    if (_loading || _wallet == null) {
      return Scaffold(
        backgroundColor: AppColors.getBackgroundColor(context),
        appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
        body: const Center(
            child: CircularProgressIndicator(color: AppColors.primaryPink)),
      );
    }

    final balance = double.tryParse(_wallet!['balance'].toString()) ?? 0.0;
    final currency = _wallet!['currency_code'] ?? '';
    final walletStatus = _wallet!['status'] ?? 'active';
    final DateTime walletCreatedAt = _wallet!['created_at'] != null
        ? DateTime.parse(_wallet!['created_at'].toString())
        : DateTime.now();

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
        title: Text(_wallet!['name'] ?? 'Shared Wallet',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.getTextPrimaryColor(context))),
        actions: [
          if (_isOwner && _closeRequest != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: _cancelCloseRequest,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.orange.withOpacity(0.4)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(CupertinoIcons.xmark_circle_fill,
                        color: Colors.orange, size: 14),
                    const SizedBox(width: 5),
                    Text('Cancel Close',
                        style: TextStyle(
                            color: Colors.orange,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ),
          if (_isOwner && _closeRequest == null && walletStatus == 'active')
            IconButton(
              icon: const Icon(CupertinoIcons.delete,
                  color: AppColors.warningRed),
              onPressed: () async {
                final activeMembers =
                    _members.where((m) => m['status'] == 'active').toList();
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CloseSharedWalletPage(
                      walletId: widget.walletId,
                      userId: widget.userId,
                      walletName: _wallet!['name'] ?? '',
                      currencyCode: currency,
                      currentBalance: balance,
                      members: activeMembers,
                    ),
                  ),
                );
                if (result == true) _loadDetail();
              },
            ),
          if (_isOwner && walletStatus == 'active')
            IconButton(
              icon:
                  Icon(CupertinoIcons.person_add, color: AppColors.primaryPink),
              onPressed: _showInviteDialog,
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primaryPink,
          labelColor: AppColors.primaryPink,
          unselectedLabelColor: AppColors.getTextSecondaryColor(context),
          labelStyle:
              const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Transactions'),
            Tab(text: 'Cash Flow'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildOverview(balance, currency),
          _buildTransactions(),
          _SharedWalletCashFlowTab(
            walletId: widget.walletId,
            userId: widget.userId,
            currency: currency,
            walletCreatedAt: walletCreatedAt,
          ),
        ],
      ),
    );
  }

  Future<void> _cancelCloseRequest() async {
    final ok = await showGeneralDialog<bool>(
          context: context,
          barrierDismissible: true,
          barrierLabel: '',
          barrierColor: Colors.black54,
          transitionDuration: const Duration(milliseconds: 280),
          transitionBuilder: (ctx, anim, _, child) => SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.12),
              end: Offset.zero,
            ).animate(
                CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
            child: FadeTransition(opacity: anim, child: child),
          ),
          pageBuilder: (ctx, _, __) => Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 28),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.getSurfaceColor(context),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                // Orange header
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade600,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(28)),
                  ),
                  child: Column(children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(CupertinoIcons.arrow_uturn_left,
                          color: Colors.white, size: 26),
                    ),
                    const SizedBox(height: 14),
                    const Text('Cancel Close Request?',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: Colors.white)),
                    const SizedBox(height: 6),
                    Text('The wallet will be restored to active',
                        style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withOpacity(0.8))),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.07),
                        borderRadius: BorderRadius.circular(14),
                        border:
                            Border.all(color: Colors.orange.withOpacity(0.2)),
                      ),
                      child: Row(children: [
                        Icon(CupertinoIcons.info_circle,
                            color: Colors.orange.shade700, size: 16),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'All pending votes will be cleared. Members will be able to use the wallet again.',
                            style: TextStyle(
                                fontSize: 12,
                                color: Colors.orange.shade800,
                                height: 1.4),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 20),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: BorderSide(
                                color: AppColors.getDividerColor(context)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          child: Text('Keep it',
                              style: TextStyle(
                                  color:
                                      AppColors.getTextSecondaryColor(context),
                                  fontWeight: FontWeight.w700)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange.shade600,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                            elevation: 0,
                          ),
                          child: const Text('Yes, Cancel',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ]),
                  ]),
                ),
              ]),
            ),
          ),
        ) ??
        false;

    if (!ok) return;

    final verified = await verifyIdentity(
      context,
      reason: 'Confirm QR payment',
    );
    if (!verified) return;

    try {
      await ApiService.cancelWalletClose(
          walletId: widget.walletId, userId: widget.userId);
      _loadDetail();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString()), backgroundColor: Colors.red));
    }
  }
  // ── OVERVIEW ──────────────────────────────────────────────────────────────

  Widget _buildOverview(double balance, String currency) {
    final walletStatus = _wallet!['status'] ?? 'active';
    return RefreshIndicator(
      color: AppColors.primaryPink,
      onRefresh: _loadDetail,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_closeRequest != null) ...[
            _buildCloseRequestBanner(balance, currency),
            const SizedBox(height: 16),
          ] else if (walletStatus == 'closing' && !_isOwner) ...[
            _buildClosingBanner(),
            const SizedBox(height: 16),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primaryPink, AppColors.darkPink],
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                    color: AppColors.primaryPink.withOpacity(0.4),
                    blurRadius: 20,
                    offset: const Offset(0, 10))
              ],
            ),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(CupertinoIcons.creditcard,
                    color: Colors.white70, size: 18),
                const SizedBox(width: 6),
                Text(_wallet!['name'] ?? 'Shared Wallet',
                    style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        fontWeight: FontWeight.w600)),
              ]),
              const SizedBox(height: 16),
              Text('${balance.toStringAsFixed(2)} $currency',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text('Shared balance',
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.7), fontSize: 13)),
            ]),
          ),
          const SizedBox(height: 20),
          if (walletStatus == 'active') ...[
            Row(children: [
              Expanded(
                child: _buildActionBtn(
                  icon: CupertinoIcons.add,
                  label: 'Top Up',
                  color: AppColors.primaryPink,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TopupSharedWalletPage(
                          walletId: widget.walletId,
                          userId: widget.userId,
                          currencyCode: currency,
                          walletName: _wallet!['name'] ?? '',
                        ),
                      ),
                    );
                    _loadDetail();
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildActionBtn(
                  icon: CupertinoIcons.creditcard,
                  label: 'Pay',
                  color: AppColors.darkPink,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PaySharedWalletPage(
                          walletId: widget.walletId,
                          userId: widget.userId,
                          currencyCode: currency,
                          currentBalance: balance,
                          walletName: _wallet!['name'] ?? '',
                        ),
                      ),
                    );
                    _loadDetail();
                  },
                ),
              ),
            ]),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SharedWalletLimitScreen(
                    walletId: widget.walletId,
                    userId: widget.userId,
                    walletName: _wallet!['name'] ?? '',
                    isOwner: _isOwner,
                  ),
                ),
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.getCardColor(context),
                  borderRadius: BorderRadius.circular(16),
                  border:
                      Border.all(color: AppColors.primaryPink.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(CupertinoIcons.slider_horizontal_3,
                        color: AppColors.primaryPink, size: 18),
                    const SizedBox(width: 8),
                    const Text('Payment Limits',
                        style: TextStyle(
                            color: AppColors.primaryPink,
                            fontWeight: FontWeight.w700,
                            fontSize: 14)),
                    if (_isOwner) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primaryPink.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('Edit',
                            style: TextStyle(
                                color: AppColors.primaryPink,
                                fontSize: 10,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Members (${_members.length})',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.getTextPrimaryColor(context))),
            if (_members.length > 3)
              GestureDetector(
                onTap: () => setState(() => _showAllMembers = !_showAllMembers),
                child: Text(
                  _showAllMembers ? 'Show less' : 'See all',
                  style: const TextStyle(
                      color: AppColors.primaryPink,
                      fontWeight: FontWeight.w600,
                      fontSize: 13),
                ),
              ),
          ]),
          const SizedBox(height: 12),
          ...(_showAllMembers ? _members : _members.take(3).toList())
              .map((m) => _buildMemberRow(m)),
          if (!_showAllMembers && _members.length > 3) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => setState(() => _showAllMembers = true),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.primaryPink.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(14),
                  border:
                      Border.all(color: AppColors.primaryPink.withOpacity(0.2)),
                ),
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(CupertinoIcons.person_2_fill,
                      color: AppColors.primaryPink, size: 15),
                  const SizedBox(width: 6),
                  Text('+${_members.length - 3} more members',
                      style: const TextStyle(
                          color: AppColors.primaryPink,
                          fontWeight: FontWeight.w700,
                          fontSize: 13)),
                ]),
              ),
            ),
          ],
          const SizedBox(height: 24),
          if (_transactions.isNotEmpty) ...[
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Recent Activity',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.getTextPrimaryColor(context))),
              GestureDetector(
                onTap: () => _tabController.animateTo(1),
                child: const Text('See all',
                    style: TextStyle(
                        color: AppColors.primaryPink,
                        fontWeight: FontWeight.w600,
                        fontSize: 13)),
              ),
            ]),
            const SizedBox(height: 12),
            ..._transactions.take(3).map((tx) => _buildTxRow(tx, currency)),
          ],
        ]),
      ),
    );
  }

  Widget _buildCloseRequestBanner(double balance, String currency) {
    final cr = _closeRequest!;
    final approved = cr['approvedCount'] ?? 0;
    final total = cr['totalVotes'] ?? 0;
    final votes = List<Map<String, dynamic>>.from(cr['votes'] ?? []);
    final myVote = cr['myVote'];
    final canVote = !_isOwner && myVote == null;
    final hasRejection = (cr['rejectedCount'] ?? 0) > 0;

    return Container(
      decoration: BoxDecoration(
        color: hasRejection
            ? AppColors.warningRed.withOpacity(0.06)
            : Colors.orange.withOpacity(0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasRejection
              ? AppColors.warningRed.withOpacity(0.25)
              : Colors.orange.withOpacity(0.25),
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: hasRejection
                    ? AppColors.warningRed.withOpacity(0.12)
                    : Colors.orange.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                hasRejection
                    ? CupertinoIcons.xmark_shield_fill
                    : Icons.lock_clock,
                color: hasRejection
                    ? AppColors.warningRed
                    : Colors.orange.shade700,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasRejection
                          ? 'Close Request Rejected'
                          : 'Close Request Pending',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: hasRejection
                              ? AppColors.warningRed
                              : Colors.orange.shade800),
                    ),
                    Text(
                      hasRejection && (cr['pendingCount'] ?? 0) == 0
                          ? 'All voted — some rejected. Choose next step below'
                          : hasRejection
                              ? 'Some rejected · ${cr['pendingCount'] ?? 0} still pending'
                              : '$approved / $total members approved',
                      style: TextStyle(
                          fontSize: 12,
                          color: AppColors.getTextSecondaryColor(context)),
                    ),
                  ]),
            ),
          ]),
        ),

        // Progress bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: total > 0 ? approved / total : 0,
              minHeight: 4,
              backgroundColor: AppColors.getDividerColor(context),
              valueColor: AlwaysStoppedAnimation<Color>(
                  hasRejection ? AppColors.warningRed : Colors.orange.shade600),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Vote rows
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: votes.map((v) {
              final vote = v['vote'] as String?;
              final name = v['username'] as String? ?? '';
              // *** FIX: check if this vote row belongs to current user ***
              final isMe = (v['userId'] as int?) == widget.userId;
              final reason = v['rejectReason'] as String?;
              final rejectMode = v['rejectMode'] as String?;
              final isApproved = vote == 'approve';
              final isRejected = vote == 'reject';
              final isPending = vote == null;

              Color dotColor = isPending
                  ? Colors.grey
                  : isApproved
                      ? Colors.green.shade500
                      : AppColors.warningRed;

              String? preferredDist;
              if (isRejected &&
                  rejectMode != null &&
                  rejectMode.startsWith('wrong_distribution:')) {
                preferredDist =
                    rejectMode.replaceFirst('wrong_distribution:', '');
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.getCardColor(context),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isRejected
                          ? AppColors.warningRed.withOpacity(0.3)
                          : isApproved
                              ? Colors.green.withOpacity(0.2)
                              : AppColors.getDividerColor(context),
                    ),
                  ),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                                color: dotColor, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            // *** FIX: append (you) when isMe ***
                            child: Text(
                              isMe ? '$name (you)' : name,
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      AppColors.getTextPrimaryColor(context)),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: dotColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isPending
                                  ? 'Pending'
                                  : isApproved
                                      ? 'Approved'
                                      : 'Rejected',
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: dotColor),
                            ),
                          ),
                        ]),
                        if (isRejected) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.warningRed.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color:
                                      AppColors.warningRed.withOpacity(0.15)),
                            ),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (rejectMode != null) ...[
                                    Row(children: [
                                      Icon(
                                        rejectMode.startsWith(
                                                'wrong_distribution')
                                            ? CupertinoIcons.chart_pie_fill
                                            : CupertinoIcons
                                                .hand_thumbsdown_fill,
                                        size: 11,
                                        color: AppColors.warningRed
                                            .withOpacity(0.7),
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        rejectMode.startsWith(
                                                'wrong_distribution')
                                            ? 'Wants different distribution'
                                            : 'Not ready to close',
                                        style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.warningRed
                                                .withOpacity(0.8)),
                                      ),
                                    ]),
                                    if (preferredDist != null) ...[
                                      const SizedBox(height: 4),
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(left: 16),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color:
                                                Colors.orange.withOpacity(0.1),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            border: Border.all(
                                                color: Colors.orange
                                                    .withOpacity(0.3)),
                                          ),
                                          child: Text(
                                            'Prefers: $preferredDist',
                                            style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.orange.shade700),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                  if (reason != null && reason.isNotEmpty) ...[
                                    if (rejectMode != null)
                                      const SizedBox(height: 6),
                                    Text(
                                      '"$reason"',
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontStyle: FontStyle.italic,
                                          color:
                                              AppColors.getTextSecondaryColor(
                                                  context)),
                                    ),
                                  ],
                                ]),
                          ),
                        ],
                      ]),
                ),
              );
            }).toList(),
          ),
        ),

        // Owner decision buttons — only show after ALL members have voted
        if (_isOwner && (cr['pendingCount'] ?? 1) == 0) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _cancelCloseRequest,
                  icon: const Icon(CupertinoIcons.xmark, size: 14),
                  label: const Text('Cancel Request'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.warningRed,
                    side: BorderSide(
                        color: AppColors.warningRed.withOpacity(0.4)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final activeMembers =
                        _members.where((m) => m['status'] == 'active').toList();
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CloseSharedWalletPage(
                          walletId: widget.walletId,
                          userId: widget.userId,
                          walletName: _wallet!['name'] ?? '',
                          currencyCode: currency,
                          currentBalance: balance,
                          members: activeMembers,
                        ),
                      ),
                    );
                    if (result == true) _loadDetail();
                  },
                  icon: const Icon(CupertinoIcons.refresh, size: 14),
                  label: const Text('New Proposal'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryPink,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                ),
              ),
            ]),
          ),
        ]
        // Member: hasn't voted yet — show Review & Vote button
        else if (canVote) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange.shade600,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12))),
                onPressed: () async {
                  final dist = Map<int, double>.from(
                    (cr['distribution'] as Map).map((k, v) => MapEntry(
                        int.parse(k.toString()), (v as num).toDouble())),
                  );
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CloseVotePage(
                        walletId: widget.walletId,
                        userId: widget.userId,
                        walletName: _wallet!['name'] ?? '',
                        currencyCode: currency,
                        currentBalance: balance,
                        distributionMode: cr['distributionMode'] ?? '',
                        distribution: dist,
                        allVotes:
                            List<Map<String, dynamic>>.from(cr['votes'] ?? []),
                      ),
                    ),
                  );
                  if (result == true) _loadDetail();
                },
                child: const Text('Review & Vote',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ]
        // Member: already voted
        else if (!_isOwner && myVote != null) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: myVote == 'approve'
                    ? Colors.green.withOpacity(0.07)
                    : AppColors.warningRed.withOpacity(0.07),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: myVote == 'approve'
                        ? Colors.green.withOpacity(0.2)
                        : AppColors.warningRed.withOpacity(0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(
                      myVote == 'approve'
                          ? CupertinoIcons.checkmark_circle_fill
                          : CupertinoIcons.xmark_circle_fill,
                      size: 16,
                      color: myVote == 'approve'
                          ? Colors.green.shade600
                          : AppColors.warningRed,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      myVote == 'approve'
                          ? 'You approved this request'
                          : 'You rejected this request',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: myVote == 'approve'
                              ? Colors.green.shade600
                              : AppColors.warningRed),
                    ),
                  ]),
                  if (myVote == 'reject') ...[
                    const SizedBox(height: 5),
                    Text(
                      'Waiting for the owner to decide next steps.',
                      style: TextStyle(
                          fontSize: 11,
                          color: AppColors.getTextSecondaryColor(context)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ] else ...[
          const SizedBox(height: 14),
        ],
      ]),
    );
  }

  Widget _buildClosingBanner() => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: AppColors.warningRed.withOpacity(0.07),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.warningRed.withOpacity(0.2))),
        child: const Row(children: [
          Icon(CupertinoIcons.info_circle,
              color: AppColors.warningRed, size: 16),
          SizedBox(width: 8),
          Expanded(
            child: Text(
                'This wallet is pending closure. New transactions are paused.',
                style: TextStyle(fontSize: 12, color: AppColors.warningRed)),
          ),
        ]),
      );

  Widget _buildActionBtn({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: color.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 4))
            ],
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Text(label,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15)),
          ]),
        ),
      );

  Widget _buildMemberRow(Map<String, dynamic> member) {
    final isActive = member['status'] == 'active';
    final isOwner = member['role'] == 'owner';
    final isPending = member['status'] == 'pending';
    final username = member['username'] ?? 'U';
    final email = member['email'] ?? '';
    final phone = member['phone_number'] ?? '';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isOwner
              ? AppColors.primaryPink.withOpacity(0.25)
              : AppColors.getDividerColor(context).withOpacity(0.6),
        ),
        boxShadow: [
          BoxShadow(
              color: isOwner
                  ? AppColors.primaryPink.withOpacity(0.05)
                  : Colors.black.withOpacity(0.02),
              blurRadius: 8,
              offset: const Offset(0, 3)),
        ],
      ),
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            gradient: isActive
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.primaryPink.withOpacity(0.8),
                      AppColors.darkPink,
                    ],
                  )
                : LinearGradient(
                    colors: [Colors.grey.shade300, Colors.grey.shade400]),
            shape: BoxShape.circle,
            boxShadow: isActive
                ? [
                    BoxShadow(
                        color: AppColors.primaryPink.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3))
                  ]
                : [],
          ),
          child: Center(
            child: Text(username[0].toUpperCase(),
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 18)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(username,
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: AppColors.getTextPrimaryColor(context))),
            const SizedBox(height: 3),
            if (email.isNotEmpty)
              Row(children: [
                Icon(CupertinoIcons.mail,
                    size: 11,
                    color: AppColors.getTextSecondaryColor(context)
                        .withOpacity(0.7)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(email,
                      style: TextStyle(
                          fontSize: 11,
                          color: AppColors.getTextSecondaryColor(context),
                          fontWeight: FontWeight.w500),
                      overflow: TextOverflow.ellipsis),
                ),
              ]),
            if (phone.isNotEmpty) ...[
              const SizedBox(height: 2),
              Row(children: [
                Icon(CupertinoIcons.phone,
                    size: 11,
                    color: AppColors.getTextSecondaryColor(context)
                        .withOpacity(0.7)),
                const SizedBox(width: 4),
                Text(phone,
                    style: TextStyle(
                        fontSize: 11,
                        color: AppColors.getTextSecondaryColor(context),
                        fontWeight: FontWeight.w500)),
              ]),
            ],
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (isOwner)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                  gradient: AppColors.primaryPinkGradient,
                  borderRadius: BorderRadius.circular(8)),
              child: const Text('Owner',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Colors.white)),
            ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isActive
                  ? Colors.green.withOpacity(0.1)
                  : Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: isActive
                      ? Colors.green.withOpacity(0.25)
                      : Colors.orange.withOpacity(0.25)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                      color: isActive
                          ? Colors.green.shade500
                          : Colors.orange.shade600,
                      shape: BoxShape.circle)),
              const SizedBox(width: 4),
              Text(isPending ? 'Pending' : 'Active',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: isActive
                          ? Colors.green.shade600
                          : Colors.orange.shade700)),
            ]),
          ),
        ]),
      ]),
    );
  }

  Widget _buildActiveTxFilterChips() {
    final chips = <Widget>[];

    for (final type in _txTypeFilter) {
      chips.add(_filterChip(
        label: type,
        onRemove: () => setState(() => _txTypeFilter.remove(type)),
      ));
    }

    if (_txMemberFilter != null) {
      chips.add(_filterChip(
        label: _txMemberFilter!,
        icon: CupertinoIcons.person_fill,
        onRemove: () => setState(() => _txMemberFilter = null),
      ));
    }

    if (chips.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ...chips,
            const SizedBox(width: 4),
            GestureDetector(
              onTap: () => setState(() {
                _txTypeFilter.clear();
                _txMemberFilter = null;
              }),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.getTextSecondaryColor(context)
                        .withOpacity(0.3),
                  ),
                ),
                child: Text(
                  'Clear all',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.getTextSecondaryColor(context),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip({
    required String label,
    IconData? icon,
    required VoidCallback onRemove,
  }) {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.primaryPink,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: Colors.white),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: onRemove,
            child:
                const Icon(CupertinoIcons.xmark, size: 11, color: Colors.white),
          ),
        ],
      ),
    );
  }
  // ── TRANSACTIONS TAB ──────────────────────────────────────────────────────

  Widget _buildTransactions() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final filtered = _filteredTx;
    final hasTypeFilter = _txTypeFilter.isNotEmpty || _txMemberFilter != null;
    final currency = _wallet?['currency_code'] ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Search Bar ──────────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Container(
            height: 42,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF2A2A2A) : const Color(0xFFF0F0F0),
              borderRadius: BorderRadius.circular(22),
            ),
            child: TextField(
              controller: _txSearchCtrl,
              onChanged: (v) => setState(() => _txSearchQuery = v),
              style: TextStyle(
                  color: AppColors.getTextPrimaryColor(context), fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Search transactions...',
                hintStyle: TextStyle(
                    color: AppColors.getTextSecondaryColor(context),
                    fontSize: 14),
                prefixIcon: Icon(CupertinoIcons.search,
                    color: AppColors.getTextSecondaryColor(context), size: 18),
                suffixIcon: _txSearchQuery.isNotEmpty
                    ? GestureDetector(
                        onTap: () {
                          _txSearchCtrl.clear();
                          setState(() => _txSearchQuery = '');
                        },
                        child: Icon(CupertinoIcons.xmark_circle_fill,
                            color: AppColors.getTextSecondaryColor(context),
                            size: 18),
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                isDense: true,
              ),
            ),
          ),
        ),

        // ── Date + Type Filter Row ──────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Row(
            children: [
              GestureDetector(
                onTap: _showTxDateSheet,
                behavior: HitTestBehavior.opaque,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(CupertinoIcons.calendar,
                        size: 15, color: AppColors.primaryPink),
                    const SizedBox(width: 6),
                    Text(
                      _txDateButtonLabel,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.getTextPrimaryColor(context)),
                    ),
                    const SizedBox(width: 4),
                    Icon(CupertinoIcons.chevron_down,
                        size: 11,
                        color: AppColors.getTextSecondaryColor(context)),
                  ],
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: _showTxTypeSheet,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: hasTypeFilter
                            ? AppColors.primaryPink.withOpacity(0.12)
                            : AppColors.getCardColor(context),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: hasTypeFilter
                              ? AppColors.primaryPink.withOpacity(0.4)
                              : AppColors.getDividerColor(context),
                        ),
                      ),
                      child: Icon(
                        CupertinoIcons.slider_horizontal_3,
                        size: 18,
                        color: hasTypeFilter
                            ? AppColors.primaryPink
                            : AppColors.getTextSecondaryColor(context),
                      ),
                    ),
                    if (hasTypeFilter)
                      Positioned(
                        top: -1,
                        right: -1,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                              color: AppColors.primaryPink,
                              shape: BoxShape.circle),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // ── Count Label ────────────────────────────────────────────────────
        _buildActiveTxFilterChips(),

        // ── Count Label ────────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Text(
            '${filtered.length} transaction${filtered.length == 1 ? '' : 's'}',
            style: TextStyle(
                fontSize: 11.5,
                color: AppColors.getTextSecondaryColor(context)),
          ),
        ),

        // ── List ───────────────────────────────────────────────────────────
        Expanded(
          child: filtered.isEmpty
              ? _buildTxEmptyState()
              : RefreshIndicator(
                  color: AppColors.primaryPink,
                  onRefresh: _loadDetail,
                  child: _buildTxGroupedList(filtered, currency),
                ),
        ),
      ],
    );
  }

  Widget _buildTxGroupedList(
      List<Map<String, dynamic>> filtered, String currency) {
    final grouped = _groupTxByDate(filtered);
    final keys = grouped.keys.toList();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      itemCount: keys.length,
      itemBuilder: (context, i) {
        final label = keys[i];
        final txs = grouped[label]!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 20, bottom: 4),
              child: Row(children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.getTextSecondaryColor(context))),
                const SizedBox(width: 10),
                Expanded(
                    child: Divider(
                        color: AppColors.getDividerColor(context),
                        thickness: 0.8)),
              ]),
            ),
            ...List.generate(
                txs.length,
                (j) => Column(children: [
                      _buildTxRow(txs[j], currency),
                      if (j < txs.length - 1)
                        Divider(
                            color: AppColors.getDividerColor(context)
                                .withOpacity(0.5),
                            thickness: 0.5,
                            height: 0),
                    ])),
          ],
        );
      },
    );
  }

  Widget _buildTxEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
                color: AppColors.primaryPink.withOpacity(0.1),
                shape: BoxShape.circle),
            child: Icon(CupertinoIcons.doc_text,
                size: 36, color: AppColors.primaryPink.withOpacity(0.6)),
          ),
          const SizedBox(height: 20),
          Text('No transactions',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.getTextPrimaryColor(context))),
          const SizedBox(height: 6),
          Text('No activity for $_txDateButtonLabel',
              style: TextStyle(
                  fontSize: 14,
                  color: AppColors.getTextSecondaryColor(context))),
        ],
      ),
    );
  }

  Widget _buildTxRow(Map<String, dynamic> tx, String currency) {
    final type = tx['type'] ?? '';
    final isTopup = type == 'topup';
    final amount = double.tryParse(tx['amount'].toString()) ?? 0.0;
    final description = tx['description'] ?? (isTopup ? 'Top-up' : 'Expense');
    final username = tx['username'] ?? '';
    final createdAt = tx['created_at'];
    final amountColor = isTopup ? Colors.green.shade600 : AppColors.warningRed;
    final typeLabel = isTopup ? 'Top-up' : 'Expense';
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SharedWalletTxDetailPage(tx: tx, currency: currency),
        ),
      ),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isTopup
                  ? Colors.green.withOpacity(0.12)
                  : AppColors.primaryPink.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isTopup
                  ? CupertinoIcons.arrow_down_circle_fill
                  : CupertinoIcons.arrow_up_circle_fill,
              size: 20,
              color: isTopup ? Colors.green.shade600 : AppColors.primaryPink,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_fmt(createdAt),
                  style: TextStyle(
                      fontSize: 12,
                      color: AppColors.getTextSecondaryColor(context))),
              const SizedBox(height: 2),
              Text(description,
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: AppColors.getTextPrimaryColor(context))),
              const SizedBox(height: 2),
              Text(username.isNotEmpty ? '$typeLabel · $username' : typeLabel,
                  style: TextStyle(
                      fontSize: 12,
                      color: AppColors.getTextSecondaryColor(context))),
            ]),
          ),
          const SizedBox(width: 10),
          Text('${isTopup ? '+' : '-'}${amount.toStringAsFixed(2)} $currency',
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: amountColor)),
        ]),
      ),
    );
  }

  String _fmt(dynamic createdAt) {
    try {
      final dt = createdAt is DateTime
          ? createdAt.toLocal()
          : DateTime.parse(createdAt.toString()).toLocal();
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
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '${dt.day} ${months[dt.month - 1]}, $h:$m';
    } catch (_) {
      return '';
    }
  }

  void _showInviteDialog() {
    final searchCtrl = TextEditingController();
    List<Map<String, dynamic>> contacts = [];
    List<Map<String, dynamic>> filtered = [];
    List<Map<String, dynamic>> serverResults = [];
    bool loadingContacts = true;
    bool searching = false;
    String query = '';

    // Already-member user ids (to exclude from suggestions)
    final memberIds = _members.map((m) => m['user_id'] as int).toSet();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        // Load contacts once on open
        if (loadingContacts) {
          ContactsService.getContacts().then((list) {
            if (!ctx.mounted) return;
            final eligible = list
                .where((c) =>
                    !memberIds.contains(c['id'] as int) &&
                    c['id'] != widget.userId)
                .toList();
            setS(() {
              contacts = eligible;
              filtered = eligible;
              loadingContacts = false;
            });
          }).catchError((_) {
            if (ctx.mounted) setS(() => loadingContacts = false);
          });
        }

        Future<void> onSearchChanged(String q) async {
          query = q.trim();
          if (query.isEmpty) {
            setS(() {
              filtered = contacts;
              serverResults = [];
              searching = false;
            });
            return;
          }
          // Filter local contacts first
          final local = ContactsService.filterContacts(contacts, query);
          setS(() {
            filtered = local;
            serverResults = [];
          });

          // If no local results and query >= 2 chars, search server
          if (local.isEmpty && query.length >= 2) {
            setS(() => searching = true);
            try {
              final session = await SecureStorageService.getUserSession();
              final myId = session?['userId'];
              final results = await ApiService.searchUsers(query);
              final eligible = results
                  .where((u) =>
                      u['id'] != myId &&
                      u['id'] != widget.userId &&
                      !memberIds.contains(u['id'] as int))
                  .toList();
              setS(() {
                serverResults = eligible;
                searching = false;
              });
            } catch (_) {
              setS(() => searching = false);
            }
          }
        }

        Future<void> invite(Map<String, dynamic> u) async {
          Navigator.pop(ctx);
          try {
            await ApiService.inviteToSharedWallet(
              walletId: widget.walletId,
              userId: widget.userId,
              invitedUserId: u['id'] as int,
            );
            await _loadDetail();
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text('Invitation sent to ${u['username']}'),
                backgroundColor: AppColors.primaryPink,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ));
            }
          } catch (e) {
            debugPrint('Invite error: $e');
          }
        }

        Widget userTile(Map<String, dynamic> u) {
          final username = u['username'] as String? ?? '';
          final email = u['email'] as String? ?? '';
          final initial = username.isNotEmpty ? username[0].toUpperCase() : '?';
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GestureDetector(
              onTap: () => invite(u),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.getCardColor(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.getDividerColor(context)),
                ),
                child: Row(children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryPinkGradient,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                        child: Text(initial,
                            style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Colors.white))),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(username,
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.getTextPrimaryColor(context))),
                        Text(email,
                            style: TextStyle(
                                fontSize: 12,
                                color:
                                    AppColors.getTextSecondaryColor(context)),
                            overflow: TextOverflow.ellipsis),
                      ])),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryPinkGradient,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text('Invite',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800)),
                  ),
                ]),
              ),
            ),
          );
        }

        final showList =
            query.isEmpty ? filtered : [...filtered, ...serverResults];

        return Container(
          height: MediaQuery.of(context).size.height * 0.75,
          decoration: BoxDecoration(
            color: AppColors.getSurfaceColor(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Handle
            Center(
                child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: AppColors.getDividerColor(context),
                  borderRadius: BorderRadius.circular(2)),
            )),
            const SizedBox(height: 16),

            Text('Invite Member',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.getTextPrimaryColor(context))),
            const SizedBox(height: 16),

            // Search bar
            Container(
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.getCardColor(context),
                borderRadius: BorderRadius.circular(23),
                border: Border.all(color: AppColors.getDividerColor(context)),
              ),
              child: TextField(
                controller: searchCtrl,
                autofocus: false,
                onChanged: onSearchChanged,
                style: TextStyle(
                    color: AppColors.getTextPrimaryColor(context),
                    fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Search contacts or username...',
                  hintStyle: TextStyle(
                      color: AppColors.getTextSecondaryColor(context),
                      fontSize: 14),
                  prefixIcon: Icon(CupertinoIcons.search,
                      color: AppColors.primaryPink, size: 18),
                  suffixIcon: query.isNotEmpty
                      ? GestureDetector(
                          onTap: () {
                            searchCtrl.clear();
                            onSearchChanged('');
                          },
                          child: Icon(CupertinoIcons.xmark_circle_fill,
                              color: AppColors.getTextSecondaryColor(context),
                              size: 18))
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Section label
            if (!loadingContacts && query.isEmpty && contacts.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text('Your Contacts',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryPink)),
              ),

            // List
            Expanded(
              child: loadingContacts
                  ? const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.primaryPink))
                  : showList.isEmpty && !searching
                      ? Center(
                          child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(CupertinoIcons.person_2,
                                size: 48,
                                color: AppColors.getDividerColor(context)),
                            const SizedBox(height: 12),
                            Text(
                              query.isEmpty
                                  ? 'No contacts to invite'
                                  : 'No users found',
                              style: TextStyle(
                                  color:
                                      AppColors.getTextSecondaryColor(context),
                                  fontWeight: FontWeight.w600),
                            ),
                          ],
                        ))
                      : ListView(
                          children: [
                            if (searching)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 12),
                                child: Center(
                                    child: CircularProgressIndicator(
                                        color: AppColors.primaryPink,
                                        strokeWidth: 2)),
                              ),
                            ...showList.map((u) => userTile(u)),
                          ],
                        ),
            ),
          ]),
        );
      }),
    );
  }
}
// ═══════════════════════════════════════════════════════════════════════════════
// CASH FLOW TAB
// ═══════════════════════════════════════════════════════════════════════════════

class _SwCategoryData {
  final String name;
  double amount;
  int count;
  final Color color;
  final IconData icon;
  final List<Map<String, dynamic>> transactions;
  _SwCategoryData({
    required this.name,
    required this.amount,
    required this.count,
    required this.color,
    required this.icon,
    required this.transactions,
  });
}

class _SharedWalletCashFlowTab extends StatefulWidget {
  final String walletId;
  final int userId;
  final String currency;
  final DateTime walletCreatedAt;

  const _SharedWalletCashFlowTab({
    required this.walletId,
    required this.userId,
    required this.currency,
    required this.walletCreatedAt,
  });

  @override
  State<_SharedWalletCashFlowTab> createState() =>
      _SharedWalletCashFlowTabState();
}

class _SharedWalletCashFlowTabState extends State<_SharedWalletCashFlowTab> {
  bool _isLoading = true;
  bool _isMoneyOut = true;
  late DateTime? _selectedMonth;
  late int _selectedYear;

  List<Map<String, dynamic>> _allTx = [];
  List<_SwCategoryData> _chartData = [];
  double _totalAmount = 0.0;

  static const Map<String, Color> _colors = {
    'Food & Drink': Color(0xFFF43F5E),
    'Transport': Color(0xFF3B82F6),
    'Shopping': Color(0xFF8B5CF6),
    'Entertainment': Color(0xFFF59E0B),
    'Services': Color(0xFF06B6D4),
    'Transfer': Color(0xFF10B981),
    'Top-up': Color(0xFFEC4899),
    'Others': Color(0xFF6B7280),
  };

  static const Map<String, IconData> _icons = {
    'Food & Drink': Icons.restaurant,
    'Transport': Icons.directions_car,
    'Shopping': CupertinoIcons.bag_fill,
    'Entertainment': CupertinoIcons.film_fill,
    'Services': CupertinoIcons.wrench_fill,
    'Transfer': CupertinoIcons.arrow_right_arrow_left_circle_fill,
    'Top-up': CupertinoIcons.creditcard_fill,
    'Others': CupertinoIcons.ellipsis_circle_fill,
  };

  String _categorise(Map<String, dynamic> tx) {
    final type = (tx['type'] ?? '').toString().toLowerCase();
    final desc = (tx['description'] ?? '').toString().toLowerCase();
    if (type == 'topup') return 'Top-up';
    if (desc.contains('split bill') ||
        desc.contains('split-bill') ||
        desc.contains('splitbill')) return 'Transfer';
    const foodKw = [
      'food',
      'drink',
      'cafe',
      'coffee',
      'restaurant',
      'mamak',
      'makan',
      'burger',
      'pizza',
      'kfc',
      'mcdonalds',
      'mcd',
      'subway',
      'sushi',
      'nasi',
      'mee',
      'roti',
      'teh',
      'boba',
      'bubble tea',
      'bakery',
      'grocery',
      'market',
      'supermarket',
      'mydin',
      'tesco',
      'aeon',
      'jaya grocer',
      'giant',
      'lotus'
    ];
    if (foodKw.any((k) => desc.contains(k))) return 'Food & Drink';
    const transportKw = [
      'grab',
      'uber',
      'taxi',
      'bus',
      'train',
      'lrt',
      'mrt',
      'ktm',
      'monorail',
      'rapidkl',
      'touch n go',
      'tng',
      'parking',
      'toll',
      'petrol',
      'shell',
      'petronas',
      'petron',
      'caltex',
      'fuel'
    ];
    if (transportKw.any((k) => desc.contains(k))) return 'Transport';
    const entertainKw = [
      'cinema',
      'movie',
      'film',
      'gsc',
      'tgv',
      'mbo',
      'netflix',
      'spotify',
      'youtube',
      'game',
      'steam',
      'playstation',
      'xbox',
      'concert',
      'ticket',
      'event',
      'theme park'
    ];
    if (entertainKw.any((k) => desc.contains(k))) return 'Entertainment';
    const serviceKw = [
      'service',
      'bill',
      'utility',
      'electricity',
      'water',
      'internet',
      'unifi',
      'maxis',
      'celcom',
      'digi',
      'umobile',
      'broadband',
      'insurance',
      'hospital',
      'clinic',
      'doctor',
      'pharmacy',
      'medical',
      'subscription',
      'fee',
      'charge',
      'repair',
      'maintenance'
    ];
    if (serviceKw.any((k) => desc.contains(k))) return 'Services';
    const shoppingKw = [
      'shop',
      'store',
      'mall',
      'online',
      'lazada',
      'shopee',
      'zalora',
      'fashion',
      'clothes',
      'shoes',
      'electronics',
      'apple',
      'samsung',
      'ikea',
      'hardware',
      'book',
      'stationery'
    ];
    if (shoppingKw.any((k) => desc.contains(k))) return 'Shopping';
    return 'Others';
  }

  int get _startYear => widget.walletCreatedAt.year;
  List<int> get _availableYears {
    final now = DateTime.now().year;
    return List.generate(now - _startYear + 1, (i) => _startYear + i);
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
    _selectedYear = now.year;
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final txList = await ApiService.getSharedWalletAllTransactions(
          widget.walletId, widget.userId);
      setState(() => _allTx = txList);
      _processData();
    } catch (e) {
      debugPrint('Error loading shared wallet cashflow: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _processData() {
    final Map<String, _SwCategoryData> grouped = {};
    _totalAmount = 0.0;
    final now = DateTime.now();
    for (var tx in _allTx) {
      DateTime tDate;
      try {
        tDate = DateTime.parse(
                tx['created_at']?.toString() ?? now.toIso8601String())
            .toLocal();
      } catch (_) {
        tDate = now;
      }
      if (tDate.year != _selectedYear) continue;
      if (_selectedMonth != null && tDate.month != _selectedMonth!.month)
        continue;
      final bool isTopup =
          (tx['type'] ?? '').toString().toLowerCase() == 'topup';
      if (_isMoneyOut && isTopup) continue;
      if (!_isMoneyOut && !isTopup) continue;
      final double amount =
          (double.tryParse(tx['amount']?.toString() ?? '0') ?? 0.0).abs();
      final String cat = _categorise(tx);
      if (grouped.containsKey(cat)) {
        grouped[cat]!.amount += amount;
        grouped[cat]!.count += 1;
        grouped[cat]!.transactions.add(tx);
      } else {
        grouped[cat] = _SwCategoryData(
          name: cat,
          amount: amount,
          count: 1,
          color: _colors[cat]!,
          icon: _icons[cat]!,
          transactions: [tx],
        );
      }
      _totalAmount += amount;
    }
    setState(() {
      _chartData = grouped.values.toList()
        ..sort((a, b) => b.amount.compareTo(a.amount));
    });
  }

  String get _periodLabel {
    const m = [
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
    if (_selectedMonth == null) return 'All $_selectedYear';
    return '${m[_selectedMonth!.month - 1]} $_selectedYear';
  }

  void _showMonthYearPicker() {
    final now = DateTime.now();
    int sheetYear = _selectedYear;
    int? sheetMonth = _selectedMonth?.month;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        final int maxMonth = sheetYear == now.year ? now.month : 12;
        List<int?> months = [null];
        for (int m = 1; m <= maxMonth; m++) months.add(m);
        const mNames = [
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
        final years = _availableYears;
        return Container(
          height: MediaQuery.of(ctx).size.height * 0.55,
          decoration: BoxDecoration(
            color: AppColors.getSurfaceColor(context),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(children: [
            const SizedBox(height: 12),
            Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: AppColors.getDividerColor(context),
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Select Period',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.getTextPrimaryColor(context))),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel',
                            style: TextStyle(color: AppColors.primaryPink))),
                  ]),
            ),
            const SizedBox(height: 8),
            Expanded(
                child: Row(children: [
              Expanded(
                child: ListView.builder(
                  itemCount: months.length,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemBuilder: (_, i) {
                    final m = months[i];
                    final label = m == null ? 'All' : mNames[m - 1];
                    final isSel = sheetMonth == m;
                    return GestureDetector(
                      onTap: () => setS(() => sheetMonth = m),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 14, horizontal: 24),
                        decoration: BoxDecoration(
                            border: Border(
                                bottom: BorderSide(
                                    color: AppColors.getDividerColor(context)
                                        .withOpacity(0.3)))),
                        child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(label,
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: isSel
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isSel
                                          ? AppColors.primaryPink
                                          : AppColors.getTextPrimaryColor(
                                              context))),
                              if (isSel)
                                const Icon(CupertinoIcons.checkmark,
                                    color: AppColors.primaryPink, size: 16),
                            ]),
                      ),
                    );
                  },
                ),
              ),
              VerticalDivider(
                  width: 1, color: AppColors.getDividerColor(context)),
              SizedBox(
                width: 120,
                child: ListView.builder(
                  itemCount: years.length,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemBuilder: (_, i) {
                    final y = years[i];
                    final isSel = sheetYear == y;
                    return GestureDetector(
                      onTap: () => setS(() {
                        sheetYear = y;
                        final maxM = y == now.year ? now.month : 12;
                        if (sheetMonth != null && sheetMonth! > maxM)
                          sheetMonth = null;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 14, horizontal: 16),
                        decoration: BoxDecoration(
                          color: isSel
                              ? AppColors.primaryPink.withOpacity(0.1)
                              : Colors.transparent,
                          border: Border(
                              bottom: BorderSide(
                                  color: AppColors.getDividerColor(context)
                                      .withOpacity(0.3))),
                        ),
                        child: Text('$y',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight:
                                    isSel ? FontWeight.w700 : FontWeight.w500,
                                color: isSel
                                    ? AppColors.primaryPink
                                    : AppColors.getTextPrimaryColor(context))),
                      ),
                    );
                  },
                ),
              ),
            ])),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPink,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26)),
                        elevation: 0),
                    onPressed: () {
                      Navigator.pop(ctx);
                      setState(() {
                        _selectedYear = sheetYear;
                        _selectedMonth = sheetMonth == null
                            ? null
                            : DateTime(sheetYear, sheetMonth!);
                      });
                      _processData();
                    },
                    child: const Text('Confirm',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ),
          ]),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading
        ? const Center(
            child: CircularProgressIndicator(color: AppColors.primaryPink))
        : Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Column(children: [
                GestureDetector(
                  onTap: _showMonthYearPicker,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest
                          .withOpacity(0.5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(CupertinoIcons.calendar,
                          color: AppColors.primaryPink, size: 18),
                      const SizedBox(width: 8),
                      Text(_periodLabel,
                          style: TextStyle(
                              color: AppColors.getTextPrimaryColor(context),
                              fontWeight: FontWeight.w700,
                              fontSize: 15)),
                      const SizedBox(width: 6),
                      Icon(CupertinoIcons.chevron_down,
                          color: AppColors.getTextSecondaryColor(context),
                          size: 14),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  height: 44,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest
                        .withOpacity(0.5),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(children: [
                    Expanded(child: _buildToggle('Money out', _isMoneyOut)),
                    Expanded(child: _buildToggle('Money in', !_isMoneyOut)),
                  ]),
                ),
              ]),
            ),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(children: [
                  if (_totalAmount > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: SizedBox(
                        height: 300,
                        child: CustomPaint(
                          painter: _SwDonutPainter(
                            data: _chartData,
                            total: _totalAmount,
                            centerLabel:
                                _isMoneyOut ? 'Total Spent' : 'Total In',
                            centerAmount:
                                '${widget.currency} ${_totalAmount.toStringAsFixed(2)}',
                            textColor: AppColors.getTextPrimaryColor(context),
                            secondaryTextColor:
                                AppColors.getTextSecondaryColor(context),
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    )
                  else
                    SizedBox(
                      height: 200,
                      child: Center(
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(CupertinoIcons.chart_pie,
                              size: 48,
                              color: AppColors.getDividerColor(context)),
                          const SizedBox(height: 12),
                          Text(
                              'No ${_isMoneyOut ? 'expenses' : 'top-ups'} this period',
                              style: TextStyle(
                                  color:
                                      AppColors.getTextSecondaryColor(context),
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ),
                  if (_chartData.isNotEmpty)
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                      itemCount: _chartData.length,
                      itemBuilder: (context, index) {
                        final item = _chartData[index];
                        final pct = (item.amount / _totalAmount) * 100;
                        return GestureDetector(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => _SwCategoryDetailPage(
                                categoryName: item.name,
                                transactions: item.transactions,
                                currency: widget.currency,
                                isMoneyOut: _isMoneyOut,
                                periodLabel: _periodLabel,
                                color: item.color,
                                icon: item.icon,
                                selectedMonth: _selectedMonth,
                                selectedYear: _selectedYear,
                              ),
                            ),
                          ),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  AppColors.primaryPink.withOpacity(0.05),
                                  AppColors.getCardColor(context)
                                ],
                              ),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color:
                                      AppColors.primaryPink.withOpacity(0.15)),
                            ),
                            child: Row(children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                    color: item.color.withOpacity(0.12),
                                    shape: BoxShape.circle),
                                child: Icon(item.icon,
                                    color: item.color, size: 22),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(item.name,
                                                style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppColors
                                                        .getTextPrimaryColor(
                                                            context))),
                                            Row(children: [
                                              Text(
                                                  '${widget.currency} ${item.amount.toStringAsFixed(2)}',
                                                  style: TextStyle(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: AppColors
                                                          .getTextPrimaryColor(
                                                              context))),
                                              const SizedBox(width: 4),
                                              Icon(CupertinoIcons.chevron_right,
                                                  size: 13,
                                                  color: AppColors
                                                          .getTextSecondaryColor(
                                                              context)
                                                      .withOpacity(0.5)),
                                            ]),
                                          ]),
                                      const SizedBox(height: 4),
                                      Text(
                                          '${item.count} transaction${item.count > 1 ? 's' : ''}  •  ${pct.toStringAsFixed(1)}%',
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: AppColors
                                                  .getTextSecondaryColor(
                                                      context))),
                                      const SizedBox(height: 8),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(3),
                                        child: LinearProgressIndicator(
                                          value: item.amount / _totalAmount,
                                          minHeight: 6,
                                          backgroundColor:
                                              AppColors.getDividerColor(context)
                                                  .withOpacity(0.4),
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                  item.color),
                                        ),
                                      ),
                                    ]),
                              ),
                            ]),
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 20),
                ]),
              ),
            ),
          ]);
  }

  Widget _buildToggle(String title, bool isSelected) {
    return GestureDetector(
      onTap: () => setState(() {
        _isMoneyOut = title == 'Money out';
        _processData();
      }),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryPink : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(title,
            style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected
                    ? Colors.white
                    : AppColors.getTextSecondaryColor(context))),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// CATEGORY DETAIL PAGE
// ═══════════════════════════════════════════════════════════════════════════════

class _SwCategoryDetailPage extends StatefulWidget {
  final String categoryName;
  final List<Map<String, dynamic>> transactions;
  final String currency;
  final bool isMoneyOut;
  final String periodLabel;
  final Color color;
  final IconData icon;
  final DateTime? selectedMonth;
  final int selectedYear;

  const _SwCategoryDetailPage({
    required this.categoryName,
    required this.transactions,
    required this.currency,
    required this.isMoneyOut,
    required this.periodLabel,
    required this.color,
    required this.icon,
    required this.selectedMonth,
    required this.selectedYear,
  });

  @override
  State<_SwCategoryDetailPage> createState() => _SwCategoryDetailPageState();
}

class _SwCategoryDetailPageState extends State<_SwCategoryDetailPage> {
  late DateTime _filterStart;
  late DateTime _filterEnd;

  late int _daysInMonth;
  late int _firstWeekday;

  bool get _isAllMode => widget.selectedMonth == null;

  @override
  void initState() {
    super.initState();
    if (_isAllMode) {
      _filterStart = DateTime(widget.selectedYear, 1, 1);
      _filterEnd = DateTime(widget.selectedYear, 12, 31, 23, 59, 59);
    } else {
      final y = widget.selectedMonth!.year;
      final m = widget.selectedMonth!.month;
      _daysInMonth = DateTime(y, m + 1, 0).day;
      _firstWeekday = DateTime(y, m, 1).weekday % 7;
      if (widget.transactions.isEmpty) {
        _filterStart = DateTime(y, m, 1);
        _filterEnd = DateTime(y, m, _daysInMonth, 23, 59, 59);
      } else {
        final dates = widget.transactions
            .map((t) => DateTime.parse(t['created_at']?.toString() ??
                    DateTime.now().toIso8601String())
                .toLocal())
            .toList()
          ..sort();
        _filterStart =
            DateTime(dates.first.year, dates.first.month, dates.first.day);
        _filterEnd = DateTime(
            dates.last.year, dates.last.month, dates.last.day, 23, 59, 59);
      }
    }
  }

  void _showDateRangePicker() {
    if (_isAllMode) return;
    DateTime tempStart = _filterStart;
    DateTime tempEnd = _filterEnd;
    bool isSelectingEnd = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.getSurfaceColor(context),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (ctx) => StatefulBuilder(builder: (context, setModalState) {
        String formatDate(DateTime d) {
          const mths = [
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
          return '${d.day} ${mths[d.month - 1]} ${d.year.toString().substring(2)}';
        }

        void onDayTapped(int day) {
          final tapped = DateTime(
              widget.selectedMonth!.year, widget.selectedMonth!.month, day);
          setModalState(() {
            if (!isSelectingEnd) {
              tempStart = tapped;
              tempEnd =
                  DateTime(tapped.year, tapped.month, tapped.day, 23, 59, 59);
              isSelectingEnd = true;
            } else {
              if (tapped.isBefore(tempStart)) {
                tempStart = tapped;
                tempEnd =
                    DateTime(tapped.year, tapped.month, tapped.day, 23, 59, 59);
              } else {
                tempEnd =
                    DateTime(tapped.year, tapped.month, tapped.day, 23, 59, 59);
                isSelectingEnd = false;
              }
            }
          });
        }

        const mNames = [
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
        return Container(
          height: 580,
          padding: const EdgeInsets.all(24),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Custom date range',
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.getTextPrimaryColor(context))),
            const SizedBox(height: 24),
            Row(children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: !isSelectingEnd
                        ? AppColors.primaryPink.withOpacity(0.15)
                        : AppColors.getCardColor(context),
                    border: Border.all(
                        color: !isSelectingEnd
                            ? AppColors.primaryPink
                            : AppColors.getDividerColor(context)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(formatDate(tempStart),
                      style: TextStyle(
                          color: !isSelectingEnd
                              ? AppColors.primaryPink
                              : AppColors.getTextPrimaryColor(context),
                          fontWeight: FontWeight.w600,
                          fontSize: 15)),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text('–',
                    style: TextStyle(color: Colors.grey, fontSize: 16)),
              ),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: isSelectingEnd
                        ? AppColors.primaryPink.withOpacity(0.15)
                        : AppColors.getCardColor(context),
                    border: Border.all(
                        color: isSelectingEnd
                            ? AppColors.primaryPink
                            : AppColors.getDividerColor(context)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(formatDate(tempEnd),
                      style: TextStyle(
                          color: isSelectingEnd
                              ? AppColors.primaryPink
                              : AppColors.getTextPrimaryColor(context),
                          fontWeight: FontWeight.w600,
                          fontSize: 15)),
                ),
              ),
            ]),
            const SizedBox(height: 32),
            Center(
              child: Text(
                '${mNames[widget.selectedMonth!.month - 1]} ${widget.selectedMonth!.year}',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.getTextPrimaryColor(context)),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: ['S', 'M', 'T', 'W', 'T', 'F', 'S']
                  .map((d) => SizedBox(
                      width: 30,
                      child: Text(d,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Colors.grey,
                              fontWeight: FontWeight.w600))))
                  .toList(),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7, mainAxisSpacing: 8, crossAxisSpacing: 8),
                itemCount: _daysInMonth + _firstWeekday,
                itemBuilder: (ctx, index) {
                  if (index < _firstWeekday) return const SizedBox();
                  int day = index - _firstWeekday + 1;
                  DateTime cellDate = DateTime(widget.selectedMonth!.year,
                      widget.selectedMonth!.month, day);
                  final now = DateTime.now();
                  final today = DateTime(now.year, now.month, now.day);
                  bool isFuture = cellDate.isAfter(today);
                  bool isStart = cellDate.year == tempStart.year &&
                      cellDate.month == tempStart.month &&
                      cellDate.day == tempStart.day;
                  bool isEnd = cellDate.year == tempEnd.year &&
                      cellDate.month == tempEnd.month &&
                      cellDate.day == tempEnd.day;
                  bool inRange =
                      cellDate.isAfter(tempStart) && cellDate.isBefore(tempEnd);
                  return GestureDetector(
                    onTap: isFuture ? null : () => onDayTapped(day),
                    child: Container(
                      decoration: BoxDecoration(
                        color: (isStart || isEnd)
                            ? AppColors.primaryPink
                            : (inRange
                                ? AppColors.primaryPink.withOpacity(0.15)
                                : Colors.transparent),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(day.toString(),
                          style: TextStyle(
                            color: isFuture
                                ? AppColors.getDividerColor(context)
                                : ((isStart || isEnd)
                                    ? Colors.white
                                    : (inRange
                                        ? AppColors.primaryPink
                                        : AppColors.getTextPrimaryColor(
                                            context))),
                            fontWeight: (isStart || isEnd || inRange)
                                ? FontWeight.bold
                                : FontWeight.normal,
                          )),
                    ),
                  );
                },
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 54),
                backgroundColor: AppColors.primaryPink,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                elevation: 0,
              ),
              onPressed: () {
                setState(() {
                  _filterStart = tempStart;
                  _filterEnd = tempEnd;
                });
                Navigator.pop(context);
              },
              child: const Text('Apply Filter',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold)),
            ),
          ]),
        );
      }),
    );
  }

  String _formatDisplayDateRange() {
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
    if (_isAllMode) return 'All ${widget.selectedYear}';
    final s =
        '${_filterStart.day.toString().padLeft(2, '0')} ${months[_filterStart.month - 1]}';
    final e =
        '${_filterEnd.day.toString().padLeft(2, '0')} ${months[_filterEnd.month - 1]}';
    if (_filterStart.day == _filterEnd.day &&
        _filterStart.month == _filterEnd.month) return s;
    return '$s - $e';
  }

  String _fmt(dynamic createdAt) {
    try {
      final dt = createdAt is DateTime
          ? createdAt.toLocal()
          : DateTime.parse(createdAt.toString()).toLocal();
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
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '${dt.day} ${months[dt.month - 1]}, $h:$m';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.transactions.where((t) {
      final d = DateTime.parse(
              t['created_at']?.toString() ?? DateTime.now().toIso8601String())
          .toLocal();
      return d.isAfter(_filterStart.subtract(const Duration(seconds: 1))) &&
          d.isBefore(_filterEnd.add(const Duration(seconds: 1)));
    }).toList()
      ..sort((a, b) {
        final da = DateTime.parse(
            a['created_at']?.toString() ?? DateTime.now().toIso8601String());
        final db = DateTime.parse(
            b['created_at']?.toString() ?? DateTime.now().toIso8601String());
        return db.compareTo(da);
      });

    final double total = filtered.fold(
        0.0,
        (s, t) =>
            s + (double.tryParse(t['amount']?.toString() ?? '0') ?? 0.0).abs());

    return Scaffold(
      backgroundColor: AppColors.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: AppColors.getCardColor(context), shape: BoxShape.circle),
            child: Icon(CupertinoIcons.back,
                color: AppColors.getTextPrimaryColor(context), size: 18),
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(widget.categoryName,
            style: TextStyle(
                color: AppColors.getTextPrimaryColor(context),
                fontWeight: FontWeight.w800,
                fontSize: 18)),
        centerTitle: true,
      ),
      body: Column(children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
          decoration: BoxDecoration(
              border: Border(
                  bottom: BorderSide(
                      color: AppColors.getDividerColor(context)
                          .withOpacity(0.5)))),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              GestureDetector(
                onTap: _isAllMode ? null : _showDateRangePicker,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.primaryPink.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: AppColors.primaryPink.withOpacity(0.3)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(
                        _isAllMode
                            ? CupertinoIcons.calendar
                            : CupertinoIcons.calendar_today,
                        color: AppColors.primaryPink,
                        size: 16),
                    const SizedBox(width: 8),
                    Text(_formatDisplayDateRange(),
                        style: const TextStyle(
                            color: AppColors.primaryPink,
                            fontWeight: FontWeight.w700,
                            fontSize: 13)),
                    if (!_isAllMode) ...[
                      const SizedBox(width: 4),
                      const Icon(CupertinoIcons.chevron_down,
                          color: AppColors.primaryPink, size: 12),
                    ],
                  ]),
                ),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(widget.isMoneyOut ? 'Total Spent' : 'Total In',
                    style: TextStyle(
                        fontSize: 11,
                        color: AppColors.getTextSecondaryColor(context),
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text('${widget.currency} ${total.toStringAsFixed(2)}',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.getTextPrimaryColor(context))),
              ]),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text('No transactions in this date range',
                      style: TextStyle(
                          color: AppColors.getTextSecondaryColor(context),
                          fontWeight: FontWeight.w500)))
              : ListView.separated(
                  padding: const EdgeInsets.all(20),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => Divider(
                      color:
                          AppColors.getDividerColor(context).withOpacity(0.5),
                      height: 16,
                      thickness: 0.5,
                      indent: 58),
                  itemBuilder: (_, i) {
                    final tx = filtered[i];
                    final isTopup =
                        (tx['type'] ?? '').toString().toLowerCase() == 'topup';
                    final amount =
                        (double.tryParse(tx['amount']?.toString() ?? '0') ??
                                0.0)
                            .abs();
                    final desc =
                        tx['description'] ?? (isTopup ? 'Top-up' : 'Expense');
                    final username = tx['username'] ?? '';

                    return GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SharedWalletTxDetailPage(
                            tx: tx,
                            currency: widget.currency,
                          ),
                        ),
                      ),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                    color: isTopup
                                        ? Colors.green.withOpacity(0.12)
                                        : widget.color.withOpacity(0.12),
                                    shape: BoxShape.circle),
                                child: Icon(
                                    isTopup
                                        ? CupertinoIcons.arrow_down_circle_fill
                                        : CupertinoIcons.arrow_up_circle_fill,
                                    size: 18,
                                    color: isTopup
                                        ? Colors.green.shade600
                                        : widget.color),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(_fmt(tx['created_at']),
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: AppColors
                                                  .getTextSecondaryColor(
                                                      context))),
                                      const SizedBox(height: 2),
                                      Text(desc,
                                          style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color:
                                                  AppColors.getTextPrimaryColor(
                                                      context))),
                                      if (username.isNotEmpty)
                                        Text('by $username',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: AppColors
                                                    .getTextSecondaryColor(
                                                        context))),
                                    ]),
                              ),
                              const SizedBox(width: 10),
                              Row(children: [
                                Text(
                                  '${isTopup ? '+' : '-'}${amount.toStringAsFixed(2)} ${widget.currency}',
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: isTopup
                                          ? Colors.green.shade600
                                          : AppColors.warningRed),
                                ),
                                const SizedBox(width: 4),
                                Icon(CupertinoIcons.chevron_right,
                                    size: 12,
                                    color:
                                        AppColors.getTextSecondaryColor(context)
                                            .withOpacity(0.4)),
                              ]),
                            ]),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// DONUT PAINTER
// ═══════════════════════════════════════════════════════════════════════════════

class _SwDonutPainter extends CustomPainter {
  final List<_SwCategoryData> data;
  final double total;
  final String centerLabel;
  final String centerAmount;
  final Color textColor;
  final Color secondaryTextColor;

  _SwDonutPainter({
    required this.data,
    required this.total,
    required this.centerLabel,
    required this.centerAmount,
    required this.textColor,
    required this.secondaryTextColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (total == 0) return;
    final cx = size.width / 2;
    final cy = size.height / 2;
    final outerR = min(cx, cy) - 55;
    const strokeW = 20.0;
    final arcRect =
        Rect.fromCircle(center: Offset(cx, cy), radius: outerR - strokeW / 2);
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.butt
      ..isAntiAlias = true;

    double startAngle = -pi / 2;
    final sweeps = <double>[];
    final midAngles = <double>[];

    for (var item in data) {
      final sweep = (item.amount / total) * 2 * pi;
      sweeps.add(sweep);
      midAngles.add(startAngle + sweep / 2);
      arcPaint.color = item.color;
      canvas.drawArc(arcRect, startAngle, sweep, false, arcPaint);
      startAngle += sweep;
    }

    final lp = TextPainter(
        text: TextSpan(
            text: centerLabel,
            style: TextStyle(
                color: secondaryTextColor,
                fontSize: 11,
                fontWeight: FontWeight.w600)),
        textDirection: TextDirection.ltr)
      ..layout();
    lp.paint(canvas, Offset(cx - lp.width / 2, cy - lp.height - 3));

    final ap = TextPainter(
        text: TextSpan(
            text: centerAmount,
            style: TextStyle(
                color: textColor, fontSize: 14, fontWeight: FontWeight.w900)),
        textDirection: TextDirection.ltr)
      ..layout(maxWidth: outerR * 1.6);
    ap.paint(canvas, Offset(cx - ap.width / 2, cy + 3));

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..isAntiAlias = true;
    for (int i = 0; i < data.length; i++) {
      if (sweeps[i] / (2 * pi) < 0.05) continue;
      final mid = midAngles[i];
      final item = data[i];
      final pct = (item.amount / total * 100);
      final arcEdge = Offset(cx + outerR * cos(mid), cy + outerR * sin(mid));
      final elbow =
          Offset(cx + (outerR + 16) * cos(mid), cy + (outerR + 16) * sin(mid));
      final isRight = cos(mid) >= 0;
      final textEnd = Offset(isRight ? elbow.dx + 10 : elbow.dx - 10, elbow.dy);

      linePaint.color = item.color.withOpacity(0.8);
      canvas.drawPath(
          Path()
            ..moveTo(arcEdge.dx, arcEdge.dy)
            ..lineTo(elbow.dx, elbow.dy)
            ..lineTo(textEnd.dx, textEnd.dy),
          linePaint);
      canvas.drawCircle(
          elbow,
          3,
          Paint()
            ..color = item.color
            ..isAntiAlias = true);

      final tp = TextPainter(
        text: TextSpan(
            text: '${item.name}\n${pct.toStringAsFixed(1)}%',
            style: TextStyle(
                color: item.color,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                height: 1.3)),
        textAlign: isRight ? TextAlign.left : TextAlign.right,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 65);
      tp.paint(
          canvas,
          Offset(isRight ? textEnd.dx + 3 : textEnd.dx - tp.width - 3,
              textEnd.dy - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _SwDonutPainter old) =>
      old.data != data || old.total != total;
}
