import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/utils/auth_verifier.dart';

enum DistributionMode { equal, customPercent, giveToOne, smartRefund }

class CloseSharedWalletPage extends StatefulWidget {
  final String walletId;
  final int userId;
  final String walletName;
  final String currencyCode;
  final double currentBalance;
  final List<Map<String, dynamic>> members;

  const CloseSharedWalletPage({
    super.key,
    required this.walletId,
    required this.userId,
    required this.walletName,
    required this.currencyCode,
    required this.currentBalance,
    required this.members,
  });

  @override
  State<CloseSharedWalletPage> createState() => _CloseSharedWalletPageState();
}

class _CloseSharedWalletPageState extends State<CloseSharedWalletPage> {
  DistributionMode _mode = DistributionMode.equal;
  bool _submitting = false;

  late Map<int, double> _percentMap;
  int? _selectedRecipientId;

  List<Map<String, dynamic>> _smartData = [];
  bool _loadingSmart = false;

  List<Map<String, dynamic>> get _activeMembers =>
      widget.members.where((m) => m['status'] == 'active').toList();

  @override
  void initState() {
    super.initState();
    _percentMap = {
      for (final m in _activeMembers)
        (m['user_id'] as int): 100.0 / _activeMembers.length
    };
    if (_activeMembers.isNotEmpty) {
      _selectedRecipientId = _activeMembers.first['user_id'] as int;
    }
  }

  double get _totalPercent => _percentMap.values.fold(0, (s, v) => s + v);
  bool get _percentValid => (_totalPercent - 100).abs() < 0.01;

  String _username(int userId) {
    final m = widget.members.firstWhere(
      (m) => m['user_id'] == userId,
      orElse: () => {'username': 'Unknown'},
    );
    return m['username'] ?? 'Unknown';
  }

  Map<int, double> get _preview {
    final bal = widget.currentBalance;
    if (bal <= 0) return {};
    switch (_mode) {
      case DistributionMode.equal:
        final each = bal / _activeMembers.length;
        return {for (final m in _activeMembers) m['user_id'] as int: each};
      case DistributionMode.customPercent:
        return _percentMap.map((k, v) => MapEntry(k, bal * v / 100));
      case DistributionMode.giveToOne:
        return {
          for (final m in _activeMembers)
            m['user_id'] as int:
                (m['user_id'] == _selectedRecipientId) ? bal : 0.0
        };
      case DistributionMode.smartRefund:
        if (_smartData.isEmpty) return {};
        return {
          for (final d in _smartData)
            d['user_id'] as int: (d['refund'] as num).toDouble()
        };
    }
  }

  Future<void> _fetchSmartRefund() async {
    setState(() => _loadingSmart = true);
    try {
      final data = await ApiService.getSmartRefundPreview(
        walletId: widget.walletId,
        userId: widget.userId,
      );
      if (mounted) setState(() => _smartData = data);
    } catch (e) {
      if (mounted) _showSnack('Failed to calculate: $e', isError: true);
    } finally {
      if (mounted) setState(() => _loadingSmart = false);
    }
  }

  Future<void> _submitCloseRequest() async {
    if (_mode == DistributionMode.customPercent && !_percentValid) {
      _showSnack('Percentages must add up to 100%', isError: true);
      return;
    }
    final confirmed = await _showBeautifulConfirm();
    if (!confirmed) return;

    // PIN verification
    final hasPIN = await AuthService.hasPINSetup();
    if (!hasPIN) {
      _showSnack('Please set up a PIN first in Settings', isError: true);
      return;
    }
    if (!mounted) return;
    final verified = await verifyIdentity(
      context,
      reason: 'Confirm wallet close request',
    );
    if (!verified) return;

    setState(() => _submitting = true);
    try {
      await ApiService.initiateWalletClose(
        walletId: widget.walletId,
        userId: widget.userId,
        distributionMode: _mode.name,
        distribution: _preview,
      );
      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              const Text('Close request sent! Waiting for members to approve.'),
          backgroundColor: AppColors.primaryPink,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ));
      }
    } catch (e) {
      if (mounted) _showSnack(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<bool> _showBeautifulConfirm() async {
    return await showGeneralDialog<bool>(
          context: context,
          barrierDismissible: true,
          barrierLabel: '',
          barrierColor: Colors.black54,
          transitionDuration: const Duration(milliseconds: 300),
          transitionBuilder: (ctx, anim, _, child) => SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.15),
              end: Offset.zero,
            ).animate(
                CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
            child: FadeTransition(opacity: anim, child: child),
          ),
          pageBuilder: (ctx, _, __) => _ConfirmCloseDialog(
            walletName: widget.walletName,
            memberCount: _activeMembers.length,
            preview: _preview,
            currencyCode: widget.currencyCode,
            usernameOf: _username,
          ),
        ) ??
        false;
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red : Colors.green,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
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
        title: Text('Close Wallet',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.getTextPrimaryColor(context))),
      ),
      body: Column(children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _buildWarningBanner(),
              const SizedBox(height: 20),
              _buildBalanceCard(),
              const SizedBox(height: 24),
              _buildSectionTitle('How to distribute the balance?'),
              const SizedBox(height: 12),
              _buildModeSelector(),
              const SizedBox(height: 20),
              _buildModeDetails(),
              const SizedBox(height: 24),
              if (widget.currentBalance > 0) ...[
                _buildSectionTitle('Distribution Preview'),
                const SizedBox(height: 12),
                _buildPreview(),
                const SizedBox(height: 20),
              ],
            ]),
          ),
        ),
        _buildBottomButton(),
      ]),
    );
  }

  Widget _buildWarningBanner() => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: AppColors.warningRed.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.warningRed.withOpacity(0.3))),
        child: Row(children: [
          Icon(CupertinoIcons.exclamationmark_triangle,
              color: AppColors.warningRed, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Closing is permanent. All members must approve before the wallet is closed.',
              style: TextStyle(
                  fontSize: 12, color: AppColors.warningRed.withOpacity(0.9)),
            ),
          ),
        ]),
      );

  Widget _buildBalanceCard() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.primaryPink.withOpacity(0.15),
              AppColors.darkPink.withOpacity(0.08)
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.primaryPink.withOpacity(0.2)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.walletName,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.getTextSecondaryColor(context))),
          const SizedBox(height: 8),
          Text(
              '${widget.currentBalance.toStringAsFixed(2)} ${widget.currencyCode}',
              style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primaryPink)),
          const SizedBox(height: 4),
          Text('Balance to be distributed · ${_activeMembers.length} members',
              style: TextStyle(
                  fontSize: 12,
                  color: AppColors.getTextSecondaryColor(context))),
        ]),
      );

  Widget _buildSectionTitle(String t) => Text(t,
      style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: AppColors.getTextPrimaryColor(context)));

  Widget _buildModeSelector() {
    final modes = [
      (
        DistributionMode.equal,
        CupertinoIcons.equal,
        'Equal Split',
        'Everyone gets the same amount'
      ),
      (
        DistributionMode.customPercent,
        CupertinoIcons.chart_pie,
        'Custom %',
        'Set percentage for each member'
      ),
      (
        DistributionMode.giveToOne,
        CupertinoIcons.person,
        'Give to One',
        'All balance goes to one member'
      ),
      (
        DistributionMode.smartRefund,
        CupertinoIcons.chart_bar,
        'Smart Refund',
        'Based on who paid in vs spent'
      ),
    ];
    return Column(
      children: modes.map((item) {
        final (mode, icon, label, desc) = item;
        final isSelected = _mode == mode;
        return GestureDetector(
          onTap: () {
            setState(() => _mode = mode);
            if (mode == DistributionMode.smartRefund && _smartData.isEmpty) {
              _fetchSmartRefund();
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primaryPink.withOpacity(0.08)
                  : AppColors.getCardColor(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: isSelected
                      ? AppColors.primaryPink
                      : AppColors.getDividerColor(context),
                  width: isSelected ? 1.5 : 1),
            ),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primaryPink.withOpacity(0.12)
                        : AppColors.getBackgroundColor(context),
                    borderRadius: BorderRadius.circular(10)),
                child: Icon(icon,
                    color: isSelected
                        ? AppColors.primaryPink
                        : AppColors.getTextSecondaryColor(context),
                    size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(label,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: isSelected
                                ? AppColors.primaryPink
                                : AppColors.getTextPrimaryColor(context))),
                    const SizedBox(height: 2),
                    Text(desc,
                        style: TextStyle(
                            fontSize: 12,
                            color: AppColors.getTextSecondaryColor(context))),
                  ])),
              if (isSelected)
                const Icon(CupertinoIcons.checkmark_circle_fill,
                    color: AppColors.primaryPink, size: 20),
            ]),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildModeDetails() {
    switch (_mode) {
      case DistributionMode.equal:
        return _buildEqualInfo();
      case DistributionMode.customPercent:
        return _buildCustomPercent();
      case DistributionMode.giveToOne:
        return _buildGiveToOne();
      case DistributionMode.smartRefund:
        return _buildSmartRefund();
    }
  }

  Widget _buildEqualInfo() {
    if (_activeMembers.isEmpty) return const SizedBox();
    final each = widget.currentBalance / _activeMembers.length;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: AppColors.getCardColor(context),
          borderRadius: BorderRadius.circular(12)),
      child: Text(
        'Each of the ${_activeMembers.length} members will receive '
        '${each.toStringAsFixed(2)} ${widget.currencyCode}',
        style: TextStyle(
            fontSize: 13, color: AppColors.getTextSecondaryColor(context)),
      ),
    );
  }

  Widget _buildCustomPercent() {
    return Column(children: [
      ..._activeMembers.map((m) {
        final uid = m['user_id'] as int;
        final pct = _percentMap[uid] ?? 0.0;
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: AppColors.getCardColor(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.getDividerColor(context))),
          child: Row(children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primaryPink.withOpacity(0.1),
              child: Text(_username(uid)[0].toUpperCase(),
                  style: const TextStyle(
                      color: AppColors.primaryPink,
                      fontWeight: FontWeight.w800,
                      fontSize: 13)),
            ),
            const SizedBox(width: 10),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(_username(uid),
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: AppColors.getTextPrimaryColor(context))),
                  Text(
                      '${(widget.currentBalance * pct / 100).toStringAsFixed(2)} ${widget.currencyCode}',
                      style: TextStyle(
                          fontSize: 12,
                          color: AppColors.getTextSecondaryColor(context))),
                ])),
            SizedBox(
              width: 70,
              child: TextField(
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                controller: TextEditingController(text: pct.toStringAsFixed(1)),
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide:
                          const BorderSide(color: AppColors.primaryPink)),
                  suffixText: '%',
                ),
                onChanged: (v) {
                  final val = double.tryParse(v) ?? 0;
                  setState(() => _percentMap[uid] = val);
                },
              ),
            ),
          ]),
        );
      }),
      AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
            color: _percentValid
                ? Colors.green.withOpacity(0.08)
                : AppColors.warningRed.withOpacity(0.08),
            borderRadius: BorderRadius.circular(10)),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Total',
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.getTextPrimaryColor(context))),
          Text(
            '${_totalPercent.toStringAsFixed(1)}%  ${_percentValid ? "✓" : "(must be 100%)"}',
            style: TextStyle(
                fontWeight: FontWeight.w700,
                color: _percentValid
                    ? Colors.green.shade600
                    : AppColors.warningRed),
          ),
        ]),
      ),
    ]);
  }

  Widget _buildGiveToOne() {
    return Column(
      children: _activeMembers.map((m) {
        final uid = m['user_id'] as int;
        final isSelected = _selectedRecipientId == uid;
        return GestureDetector(
          onTap: () => setState(() => _selectedRecipientId = uid),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primaryPink.withOpacity(0.08)
                  : AppColors.getCardColor(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: isSelected
                      ? AppColors.primaryPink
                      : AppColors.getDividerColor(context),
                  width: isSelected ? 1.5 : 1),
            ),
            child: Row(children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: isSelected
                    ? AppColors.primaryPink.withOpacity(0.15)
                    : AppColors.getBackgroundColor(context),
                child: Text(_username(uid)[0].toUpperCase(),
                    style: TextStyle(
                        color: isSelected
                            ? AppColors.primaryPink
                            : AppColors.getTextSecondaryColor(context),
                        fontWeight: FontWeight.w800,
                        fontSize: 13)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(_username(uid),
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? AppColors.primaryPink
                            : AppColors.getTextPrimaryColor(context))),
              ),
              if (isSelected) ...[
                Text(
                    '${widget.currentBalance.toStringAsFixed(2)} ${widget.currencyCode}',
                    style: const TextStyle(
                        color: AppColors.primaryPink,
                        fontWeight: FontWeight.w700,
                        fontSize: 13)),
                const SizedBox(width: 6),
                const Icon(CupertinoIcons.checkmark_circle_fill,
                    color: AppColors.primaryPink, size: 18),
              ] else
                Text('0.00 ${widget.currencyCode}',
                    style: TextStyle(
                        fontSize: 12,
                        color: AppColors.getTextSecondaryColor(context))),
            ]),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSmartRefund() {
    if (_loadingSmart) {
      return const Center(
          child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(color: AppColors.primaryPink)));
    }
    if (_smartData.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: AppColors.getCardColor(context),
            borderRadius: BorderRadius.circular(12)),
        child: Column(children: [
          Text(
            'Smart Refund calculates how much each person put in vs. what they spent.',
            style: TextStyle(
                fontSize: 12, color: AppColors.getTextSecondaryColor(context)),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _fetchSmartRefund,
              icon: const Icon(Icons.calculate_outlined,
                  color: AppColors.primaryPink),
              label: const Text('Calculate',
                  style: TextStyle(color: AppColors.primaryPink)),
              style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.primaryPink)),
            ),
          ),
        ]),
      );
    }
    return Column(children: [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: Colors.blue.withOpacity(0.06),
            borderRadius: BorderRadius.circular(10)),
        child: Text(
          'Based on each member\'s top-ups minus their expenses.',
          style: TextStyle(fontSize: 11, color: Colors.blue.shade700),
        ),
      ),
      const SizedBox(height: 10),
      ..._smartData.map((d) {
        final uid = d['user_id'] as int;
        final topup = (d['total_topup'] as num).toDouble();
        final expense = (d['total_expense'] as num).toDouble();
        final refund = (d['refund'] as num).toDouble();
        final isPositive = refund >= 0;
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: AppColors.getCardColor(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.getDividerColor(context))),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.primaryPink.withOpacity(0.1),
                child: Text(_username(uid)[0].toUpperCase(),
                    style: const TextStyle(
                        color: AppColors.primaryPink,
                        fontWeight: FontWeight.w800,
                        fontSize: 12)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(_username(uid),
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: AppColors.getTextPrimaryColor(context))),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                    color: isPositive
                        ? Colors.green.withOpacity(0.1)
                        : AppColors.warningRed.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8)),
                child: Text(
                  '${isPositive ? "+" : ""}${refund.toStringAsFixed(2)} ${widget.currencyCode}',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: isPositive
                          ? Colors.green.shade600
                          : AppColors.warningRed),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              const SizedBox(width: 42),
              _statChip(
                  '↑ Paid in', topup.toStringAsFixed(2), Colors.green.shade600),
              const SizedBox(width: 8),
              _statChip(
                  '↓ Spent', expense.toStringAsFixed(2), AppColors.warningRed),
            ]),
          ]),
        );
      }),
    ]);
  }

  Widget _statChip(String label, String value, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
            color: color.withOpacity(0.06),
            borderRadius: BorderRadius.circular(6)),
        child: Text('$label: $value',
            style: TextStyle(
                fontSize: 11, color: color, fontWeight: FontWeight.w600)),
      );

  Widget _buildPreview() {
    final prev = _preview;
    if (prev.isEmpty) return const SizedBox();
    return Container(
      decoration: BoxDecoration(
          color: AppColors.getCardColor(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.getDividerColor(context))),
      child: Column(
        children: prev.entries.toList().asMap().entries.map((entry) {
          final i = entry.key;
          final uid = entry.value.key;
          final amount = entry.value.value;
          final isLast = i == prev.length - 1;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
                border: isLast
                    ? null
                    : Border(
                        bottom: BorderSide(
                            color: AppColors.getDividerColor(context)
                                .withOpacity(0.5)))),
            child: Row(children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: amount > 0
                    ? AppColors.primaryPink.withOpacity(0.1)
                    : Colors.grey.withOpacity(0.1),
                child: Text(_username(uid)[0].toUpperCase(),
                    style: TextStyle(
                        color: amount > 0 ? AppColors.primaryPink : Colors.grey,
                        fontWeight: FontWeight.w800,
                        fontSize: 11)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(_username(uid),
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: AppColors.getTextPrimaryColor(context))),
              ),
              Text(
                '${amount >= 0 ? "+" : ""}${amount.toStringAsFixed(2)} ${widget.currencyCode}',
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: amount > 0
                        ? Colors.green.shade600
                        : amount < 0
                            ? AppColors.warningRed
                            : AppColors.getTextSecondaryColor(context)),
              ),
            ]),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildBottomButton() {
    final canSubmit = _mode != DistributionMode.customPercent || _percentValid;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: AnimatedOpacity(
        opacity: canSubmit ? 1.0 : 0.4,
        duration: const Duration(milliseconds: 200),
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton.icon(
            onPressed: (canSubmit && !_submitting) ? _submitCloseRequest : null,
            icon: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : const Icon(CupertinoIcons.lock, size: 18),
            label: Text(_submitting ? 'Sending...' : 'Send Close Request',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.warningRed,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              elevation: 0,
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CONFIRM CLOSE DIALOG
// ─────────────────────────────────────────────────────────────────────────────

class _ConfirmCloseDialog extends StatelessWidget {
  final String walletName;
  final int memberCount;
  final Map<int, double> preview;
  final String currencyCode;
  final String Function(int) usernameOf;

  const _ConfirmCloseDialog({
    required this.walletName,
    required this.memberCount,
    required this.preview,
    required this.currencyCode,
    required this.usernameOf,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.getSurfaceColor(context),
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 30,
                offset: const Offset(0, 10))
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              decoration: BoxDecoration(
                color: AppColors.warningRed,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      shape: BoxShape.circle),
                  child: const Icon(CupertinoIcons.lock_shield_fill,
                      color: Colors.white, size: 28),
                ),
                const SizedBox(height: 14),
                const Text('Close Wallet?',
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: Colors.white)),
                const SizedBox(height: 6),
                Text(walletName,
                    style: TextStyle(
                        fontSize: 14,
                        color: Colors.white.withOpacity(0.8),
                        fontWeight: FontWeight.w600)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.warningRed.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: AppColors.warningRed.withOpacity(0.15)),
                      ),
                      child: Row(children: [
                        const Icon(CupertinoIcons.info_circle,
                            color: AppColors.warningRed, size: 16),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'A close request will be sent to all $memberCount members. '
                            'The wallet closes only after everyone approves.',
                            style: TextStyle(
                                fontSize: 12,
                                color: AppColors.warningRed.withOpacity(0.9),
                                height: 1.4),
                          ),
                        ),
                      ]),
                    ),
                    if (preview.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text('Balance Distribution',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.getTextPrimaryColor(context))),
                      const SizedBox(height: 10),
                      ...preview.entries.map((e) {
                        final amount = e.value;
                        if (amount <= 0) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                  color: Colors.green.withOpacity(0.1),
                                  shape: BoxShape.circle),
                              child: Center(
                                child: Text(usernameOf(e.key)[0].toUpperCase(),
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.green.shade600)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(usernameOf(e.key),
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.getTextPrimaryColor(
                                          context))),
                            ),
                            Text(
                              '+${amount.toStringAsFixed(2)} $currencyCode',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.green.shade600),
                            ),
                          ]),
                        );
                      }),
                    ],
                  ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              child: Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side:
                          BorderSide(color: AppColors.getDividerColor(context)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text('Cancel',
                        style: TextStyle(
                            color: AppColors.getTextSecondaryColor(context),
                            fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.warningRed,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                    child: const Text('Send Request',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CLOSE VOTE PAGE (member view)
// ─────────────────────────────────────────────────────────────────────────────

class CloseVotePage extends StatefulWidget {
  final String walletId;
  final int userId;
  final String walletName;
  final String currencyCode;
  final double currentBalance;
  final String distributionMode;
  final Map<int, double> distribution;
  final List<Map<String, dynamic>> allVotes;

  const CloseVotePage({
    super.key,
    required this.walletId,
    required this.userId,
    required this.walletName,
    required this.currencyCode,
    required this.currentBalance,
    required this.distributionMode,
    required this.distribution,
    this.allVotes = const [],
  });

  @override
  State<CloseVotePage> createState() => _CloseVotePageState();
}

class _CloseVotePageState extends State<CloseVotePage> {
  bool _submitting = false;

  double get _myAmount => widget.distribution[widget.userId] ?? 0.0;

  String get _modeLabel {
    switch (widget.distributionMode) {
      case 'equal':
        return 'Equal Split';
      case 'customPercent':
        return 'Custom Percentage';
      case 'giveToOne':
        return 'Give to One Member';
      case 'smartRefund':
        return 'Smart Refund';
      default:
        return widget.distributionMode;
    }
  }

  Future<void> _vote(bool approve) async {
    if (approve) {
      // PIN verify for approve
      final hasPIN = await AuthService.hasPINSetup();
      if (!hasPIN) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Please set up a PIN first'),
            backgroundColor: Colors.red,
          ));
        }
        return;
      }
      if (!mounted) return;
      final verified = await verifyIdentity(
        context,
        reason: 'Confirm wallet close approval',
      );
      if (!verified) return;
      await _submitVote(approve: true);
    } else {
      // Show reject reason bottom sheet
      final result = await _showRejectReasonSheet();
      if (result == null) return;
      await _submitVote(
        approve: false,
        rejectReason: result['reason'],
        rejectMode: result['mode'],
      );
    }
  }

  Future<void> _submitVote({
    required bool approve,
    String? rejectReason,
    String? rejectMode,
  }) async {
    setState(() => _submitting = true);
    try {
      final result = await ApiService.voteWalletClose(
        walletId: widget.walletId,
        userId: widget.userId,
        approve: approve,
        rejectReason: rejectReason,
        rejectMode: rejectMode,
      );
      if (!mounted) return;
      setState(() => _submitting = false);

      final walletClosed = result['walletClosed'] == true;

      if (walletClosed) {
        // Mark as shown in SharedPreferences so home page doesn't pop up again
        try {
          final prefs = await SharedPreferences.getInstance();
          final shownKey = 'wallet_close_shown_' +
              widget.userId.toString() +
              '_' +
              widget.walletId;
          await prefs.setBool(shownKey, true);
        } catch (_) {}
        // Everyone approved — show success screen
        final myAmount = widget.distribution[widget.userId] ?? 0.0;
        _showCloseSuccessScreen(myAmount);
      } else if (approve) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('You approved the close request.'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ));
      } else {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('You rejected the close request.'),
          backgroundColor: AppColors.warningRed,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString()), backgroundColor: Colors.red));
      }
    }
  }

  String _formatNow() {
    final now = DateTime.now();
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
    final h = now.hour.toString().padLeft(2, '0');
    final m = now.minute.toString().padLeft(2, '0');
    final day = now.day.toString();
    final month = months[now.month - 1];
    final year = now.year.toString();
    return day + ' ' + month + ' ' + year + '  ' + h + ':' + m;
  }

  void _showCloseSuccessScreen(double myAmount) {
    HapticFeedback.heavyImpact();

    final hasReceived = myAmount > 0;
    // Green theme matching split bill success
    const mainColor = Color(0xFFA8FF60);
    const bgColors = [
      Color(0xFF1B4332),
      Color(0xFF2D5016),
      Color(0xFF081C15),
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
                  // Bounce-in checkmark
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
                    'WALLET CLOSED',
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
                            color: Color(0x80000000)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.walletName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (hasReceived) ...[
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
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('You received',
                                  style: TextStyle(
                                      fontSize: 14, color: Colors.white70)),
                              Text(
                                '+ ${myAmount.toStringAsFixed(2)} ${widget.currencyCode}',
                                style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    color: mainColor),
                              ),
                            ]),
                        const SizedBox(height: 16),
                        Divider(
                            color: Colors.white.withOpacity(0.1), height: 0),
                        const SizedBox(height: 14),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Date & Time',
                                  style: TextStyle(
                                      fontSize: 13, color: Colors.white54)),
                              Text(
                                _formatNow(),
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white70),
                              ),
                            ]),
                      ]),
                    ),
                  ] else ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.25),
                        borderRadius: BorderRadius.circular(16),
                        border:
                            Border.all(color: Colors.white.withOpacity(0.1)),
                      ),
                      child: const Text(
                        'Balance has been distributed to all members.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 13, color: Colors.white60, height: 1.5),
                      ),
                    ),
                  ],
                  const Spacer(),
                  // CONTINUE button
                  Container(
                    width: double.infinity,
                    height: 60,
                    decoration: BoxDecoration(
                      color: mainColor,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: mainColor.withOpacity(0.4),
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
                          // Pop dialog, then pop all the way back to home
                          Navigator.of(dialogCtx).pop();
                          // Pop vote page back to wherever (wallet detail or home)
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context)
                                .popUntil((route) => route.isFirst);
                          }
                        },
                        child: const Center(
                          child: Text(
                            'CONTINUE',
                            style: TextStyle(
                              color: Color(0xFF081C15),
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

  Future<Map<String, dynamic>?> _showRejectReasonSheet() async {
    String selectedMode = 'dissatisfied';
    String? selectedDistribution;
    final reasonCtrl = TextEditingController();

    // Map the current distribution mode to its display label so we can exclude it
    const modeToLabel = {
      'equal': 'Equal Split',
      'customPercent': 'Custom %',
      'giveToOne': 'Give to One',
      'smartRefund': 'Smart Refund',
    };
    final currentLabel = modeToLabel[widget.distributionMode] ?? '';
    final distributionOptions = [
      'Equal Split',
      'Custom %',
      'Give to One',
      'Smart Refund',
    ].where((opt) => opt != currentLabel).toList();

    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        return Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.getSurfaceColor(context),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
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
                    const SizedBox(height: 20),
                    Row(children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                            color: AppColors.warningRed.withOpacity(0.12),
                            shape: BoxShape.circle),
                        child: const Icon(CupertinoIcons.xmark_shield_fill,
                            color: AppColors.warningRed, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Text('Reason for Rejection',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.getTextPrimaryColor(context))),
                    ]),
                    const SizedBox(height: 20),
                    Text('What is your concern?',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.getTextSecondaryColor(context))),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () =>
                              setS(() => selectedMode = 'dissatisfied'),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            padding: const EdgeInsets.symmetric(
                                vertical: 12, horizontal: 14),
                            decoration: BoxDecoration(
                              color: selectedMode == 'dissatisfied'
                                  ? AppColors.warningRed.withOpacity(0.08)
                                  : AppColors.getCardColor(context),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selectedMode == 'dissatisfied'
                                    ? AppColors.warningRed
                                    : AppColors.getDividerColor(context),
                                width: selectedMode == 'dissatisfied' ? 1.5 : 1,
                              ),
                            ),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(CupertinoIcons.hand_thumbsdown_fill,
                                      size: 18,
                                      color: selectedMode == 'dissatisfied'
                                          ? AppColors.warningRed
                                          : AppColors.getTextSecondaryColor(
                                              context)),
                                  const SizedBox(height: 6),
                                  Text('General',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: selectedMode == 'dissatisfied'
                                              ? AppColors.warningRed
                                              : AppColors.getTextPrimaryColor(
                                                  context))),
                                  Text('Not ready to close',
                                      style: TextStyle(
                                          fontSize: 10,
                                          color:
                                              AppColors.getTextSecondaryColor(
                                                  context))),
                                ]),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: () =>
                              setS(() => selectedMode = 'wrong_distribution'),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            padding: const EdgeInsets.symmetric(
                                vertical: 12, horizontal: 14),
                            decoration: BoxDecoration(
                              color: selectedMode == 'wrong_distribution'
                                  ? Colors.orange.withOpacity(0.08)
                                  : AppColors.getCardColor(context),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selectedMode == 'wrong_distribution'
                                    ? Colors.orange
                                    : AppColors.getDividerColor(context),
                                width: selectedMode == 'wrong_distribution'
                                    ? 1.5
                                    : 1,
                              ),
                            ),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(CupertinoIcons.chart_pie_fill,
                                      size: 18,
                                      color:
                                          selectedMode == 'wrong_distribution'
                                              ? Colors.orange
                                              : AppColors.getTextSecondaryColor(
                                                  context)),
                                  const SizedBox(height: 6),
                                  Text('Distribution',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: selectedMode ==
                                                  'wrong_distribution'
                                              ? Colors.orange
                                              : AppColors.getTextPrimaryColor(
                                                  context))),
                                  Text('Want a different split',
                                      style: TextStyle(
                                          fontSize: 10,
                                          color:
                                              AppColors.getTextSecondaryColor(
                                                  context))),
                                ]),
                          ),
                        ),
                      ),
                    ]),
                    if (selectedMode == 'wrong_distribution') ...[
                      const SizedBox(height: 14),
                      Text('Preferred distribution',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.getTextSecondaryColor(context))),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: distributionOptions.map((opt) {
                          final isSel = selectedDistribution == opt;
                          return GestureDetector(
                            onTap: () => setS(() => selectedDistribution = opt),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? Colors.orange.withOpacity(0.1)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isSel
                                      ? Colors.orange
                                      : AppColors.getDividerColor(context),
                                  width: isSel ? 1.5 : 1,
                                ),
                              ),
                              child: Text(opt,
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isSel
                                          ? Colors.orange
                                          : AppColors.getTextSecondaryColor(
                                              context))),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text('Additional comments (optional)',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.getTextSecondaryColor(context))),
                    const SizedBox(height: 8),
                    TextField(
                      controller: reasonCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Tell the owner why you\'re rejecting...',
                        hintStyle: TextStyle(
                            color: AppColors.getTextSecondaryColor(context)
                                .withOpacity(0.5),
                            fontSize: 13),
                        filled: true,
                        fillColor: AppColors.getCardColor(context),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                                color: AppColors.getDividerColor(context))),
                        focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide:
                                const BorderSide(color: AppColors.primaryPink)),
                        contentPadding: const EdgeInsets.all(14),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.warningRed,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        onPressed: () {
                          String mode = selectedMode;
                          if (selectedMode == 'wrong_distribution' &&
                              selectedDistribution != null) {
                            mode = 'wrong_distribution:$selectedDistribution';
                          }
                          Navigator.pop(ctx, {
                            'mode': mode,
                            'reason': reasonCtrl.text.trim().isEmpty
                                ? null
                                : reasonCtrl.text.trim(),
                          });
                        },
                        child: const Text('Submit Rejection',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15)),
                      ),
                    ),
                  ]),
            ),
          ),
        );
      }),
    );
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
        title: Text('Close Request',
            style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.getTextPrimaryColor(context))),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // ── Hero card ────────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFE53935), Color(0xFFB71C1C)],
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                    color: Colors.red.withOpacity(0.35),
                    blurRadius: 20,
                    offset: const Offset(0, 8))
              ],
            ),
            child: Column(children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    shape: BoxShape.circle),
                child: const Icon(CupertinoIcons.lock_shield_fill,
                    color: Colors.white, size: 30),
              ),
              const SizedBox(height: 16),
              const Text('Wallet Close Request',
                  style: TextStyle(
                      fontSize: 14,
                      color: Colors.white70,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(widget.walletName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Colors.white)),
            ]),
          ),

          const SizedBox(height: 20),

          // ── Your share ───────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.07),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.green.withOpacity(0.2)),
            ),
            child: Row(children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.12),
                    shape: BoxShape.circle),
                child: Icon(CupertinoIcons.money_dollar_circle_fill,
                    color: Colors.green.shade600, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('Your Share',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.getTextSecondaryColor(context))),
                    Text(
                        '+${_myAmount.toStringAsFixed(2)} ${widget.currencyCode}',
                        style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: Colors.green.shade600)),
                  ])),
            ]),
          ),

          const SizedBox(height: 16),

          // ── Distribution preview ─────────────────────────────────────
          if (widget.distribution.isNotEmpty) ...[
            Container(
              decoration: BoxDecoration(
                color: AppColors.getCardColor(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.getDividerColor(context)),
              ),
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Row(children: [
                    const Icon(CupertinoIcons.chart_pie_fill,
                        color: AppColors.primaryPink, size: 16),
                    const SizedBox(width: 8),
                    Text('Balance Distribution',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.getTextPrimaryColor(context))),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.primaryPink.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(_modeLabel,
                          style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryPink)),
                    ),
                  ]),
                ),
                Divider(height: 0, color: AppColors.getDividerColor(context)),
                ...widget.distribution.entries.map((e) {
                  final uid = e.key;
                  final amt = e.value;
                  final voteEntry = widget.allVotes.firstWhere(
                      (v) => v['userId'] == uid,
                      orElse: () => {'username': 'Member'});
                  final name = voteEntry['username'] as String? ?? 'Member';
                  final isMe = uid == widget.userId;
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Row(children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: isMe
                            ? AppColors.primaryPink.withOpacity(0.15)
                            : Colors.green.withOpacity(0.1),
                        child: Text(
                            name.isNotEmpty ? name[0].toUpperCase() : '?',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: isMe
                                    ? AppColors.primaryPink
                                    : Colors.green.shade600)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '$name${isMe ? ' (you)' : ''}',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.getTextPrimaryColor(context)),
                        ),
                      ),
                      Text(
                        '+${amt.toStringAsFixed(2)} ${widget.currencyCode}',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Colors.green.shade600),
                      ),
                    ]),
                  );
                }),
              ]),
            ),
            const SizedBox(height: 16),
          ],

          // ── Details card ──────────────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              color: AppColors.getCardColor(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.getDividerColor(context)),
            ),
            child: Column(children: [
              _detailRow(context, 'Total Balance',
                  '${widget.currentBalance.toStringAsFixed(2)} ${widget.currencyCode}'),
              Divider(height: 0, color: AppColors.getDividerColor(context)),
              _detailRow(context, 'Distribution Method', _modeLabel),
            ]),
          ),

          const SizedBox(height: 16),

          // ── Warning ───────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.07),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.orange.withOpacity(0.25)),
            ),
            child: Row(children: [
              const Icon(CupertinoIcons.exclamationmark_triangle,
                  color: Colors.orange, size: 16),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Once all members approve, the wallet will be permanently closed and balance distributed.',
                  style: TextStyle(
                      fontSize: 12, color: Colors.orange.shade800, height: 1.4),
                ),
              ),
            ]),
          ),

          const SizedBox(height: 32),

          // ── Reject button ─────────────────────────────────────────────
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: _submitting ? null : () => _vote(false),
              icon: const Icon(CupertinoIcons.xmark, size: 18),
              label: const Text('Reject',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.warningRed,
                side: const BorderSide(color: AppColors.warningRed),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),

          const SizedBox(height: 10),

          // ── Approve button ────────────────────────────────────────────
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: _submitting ? null : () => _vote(true),
              icon: _submitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.check_circle, size: 20),
              label: Text(_submitting ? 'Submitting...' : 'Approve & Close',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade600,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
            ),
          ),

          const SizedBox(height: 20),
        ]),
      ),
    );
  }

  Widget _detailRow(BuildContext context, String label, String value) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label,
              style: TextStyle(
                  fontSize: 13,
                  color: AppColors.getTextSecondaryColor(context))),
          Text(value,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.getTextPrimaryColor(context))),
        ]),
      );
}
