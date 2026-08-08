import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/services/notification_service.dart';
import 'package:intl/intl.dart';
import 'package:fyptest1/data/app_colors.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/services/secure_storage_service.dart';
import 'package:fyptest1/services/api_service.dart';
import 'package:fyptest1/services/auth_service.dart';
import 'package:fyptest1/services/contacts_service.dart';
import 'package:fyptest1/utils/auth_verifier.dart';
import 'package:fyptest1/screens/auth/pin_setup_screen.dart';
import 'package:share_plus/share_plus.dart';
import 'package:screenshot/screenshot.dart';
import 'package:path_provider/path_provider.dart';

class RecipientPage extends StatefulWidget {
  final String sendCurrency;
  final String receiveCurrency;
  final double sendAmount;
  final double receiveAmount;
  final double exchangeRate;
  final double feeAmount;
  final double feeRate;
  final List<Map<String, dynamic>> userCurrencies;

  const RecipientPage({
    super.key,
    required this.sendCurrency,
    required this.receiveCurrency,
    required this.sendAmount,
    required this.receiveAmount,
    required this.exchangeRate,
    required this.feeAmount,
    required this.feeRate,
    required this.userCurrencies,
  });

  @override
  State<RecipientPage> createState() => _RecipientPageState();
}

class _RecipientPageState extends State<RecipientPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _remarkCtrl =
      TextEditingController(text: 'Fund Transfer');
  final ScreenshotController _screenshotController = ScreenshotController();

  List<Map<String, dynamic>> _searchResults = [];
  List<Map<String, dynamic>> _contacts = [];

  Map<String, dynamic>? _selectedUser;
  bool _isSearching = false;
  bool _isSending = false;
  bool _isLoadingContacts = true;
  String _searchError = '';

  @override
  void initState() {
    super.initState();
    _fetchContacts();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _remarkCtrl.dispose();
    super.dispose();
  }

  Future<void> _shareReceipt({
    required String receiverName,
    required String remark,
    required String dateTime,
  }) async {
    final text = '''✅ Transfer Successful!

Amount: ${widget.sendCurrency} ${widget.sendAmount.toStringAsFixed(2)}
Receiver: $receiverName
Remark: $remark
Date & Time: $dateTime''';

    await Share.share(text, subject: 'Transfer Receipt');
  }

  void _showCoolResult({
    required bool isSuccess,
    required String title,
    required String message,
    String? receiverName,
    String? remark,
  }) {
    HapticFeedback.heavyImpact();

    final now = DateTime.now();
    final formattedDate = DateFormat('dd/MM/yyyy HH:mm:ss').format(now);

    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, animation, secondaryAnimation) {
        final Color mainColor =
            isSuccess ? const Color(0xFFA8FF60) : const Color(0xFFFF4D4D);
        final List<Color> bgColors = isSuccess
            ? [
                const Color(0xFF1B4332),
                const Color(0xFF2D5016),
                const Color(0xFF081C15)
              ]
            : [
                const Color.fromARGB(255, 240, 21, 54),
                const Color(0xFF6D1F2C),
                const Color(0xFF4A1625)
              ];
        final Color buttonColor =
            isSuccess ? mainColor : const Color(0xFFE50914);
        final Color buttonTextColor =
            isSuccess ? const Color(0xFF081C15) : Colors.white;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: Screenshot(
            controller: _screenshotController,
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: bgColors),
              ),
              child: SafeArea(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Spacer(),
                      TweenAnimationBuilder(
                        duration: const Duration(milliseconds: 800),
                        curve: Curves.elasticOut,
                        tween: Tween<double>(begin: 0, end: 1),
                        builder: (context, double value, child) {
                          return Transform.scale(
                            scale: value,
                            child: Image.asset(
                              isSuccess
                                  ? 'assets/correct.png'
                                  : 'assets/exclamationMark.png',
                              width: isSuccess ? 180 : 220,
                              height: isSuccess ? 180 : 220,
                              fit: BoxFit.contain,
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      Text(
                        title.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: mainColor,
                          letterSpacing: 2,
                          shadows: [
                            Shadow(
                                offset: const Offset(1, 2),
                                blurRadius: 4,
                                color: Colors.black.withOpacity(0.5))
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text(
                          message.replaceAll('Exception: ', ''),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: isSuccess ? 42 : 16,
                            color: Colors.white,
                            height: 1.2,
                            fontWeight:
                                isSuccess ? FontWeight.w900 : FontWeight.w500,
                            letterSpacing: isSuccess ? -1.0 : 0,
                          ),
                        ),
                      ),
                      if (isSuccess &&
                          receiverName != null &&
                          remark != null) ...[
                        const SizedBox(height: 32),
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(20),
                            border:
                                Border.all(color: mainColor.withOpacity(0.3)),
                          ),
                          child: Column(
                            children: [
                              _buildResultRow(
                                  'Receiver', receiverName.toUpperCase()),
                              const SizedBox(height: 16),
                              _buildResultRow('Remark', remark),
                              const SizedBox(height: 16),
                              _buildResultRow('Date & Time', formattedDate),
                            ],
                          ),
                        ),
                      ],
                      const Spacer(),
                      Row(
                        children: [
                          // Share icon button
                          if (isSuccess &&
                              receiverName != null &&
                              remark != null)
                            GestureDetector(
                              onTap: () async {
                                final image =
                                    await _screenshotController.capture();
                                if (image == null) return;
                                final dir = await getTemporaryDirectory();
                                final file = File('${dir.path}/receipt.png');
                                await file.writeAsBytes(image);
                                await Share.shareXFiles(
                                  [XFile(file.path)],
                                  subject: 'Transfer Receipt',
                                );
                              },
                              child: Container(
                                width: 60,
                                height: 60,
                                margin: const EdgeInsets.only(right: 12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: mainColor.withOpacity(0.5),
                                    width: 1.5,
                                  ),
                                ),
                                child: Icon(
                                  CupertinoIcons.share,
                                  color: mainColor,
                                  size: 26,
                                ),
                              ),
                            ),

                          // Continue button
                          Expanded(
                            child: Container(
                              height: 60,
                              decoration: BoxDecoration(
                                color: buttonColor,
                                borderRadius: BorderRadius.circular(30),
                                boxShadow: [
                                  BoxShadow(
                                    color: buttonColor.withOpacity(0.4),
                                    blurRadius: 15,
                                    offset: const Offset(0, 8),
                                  )
                                ],
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(30),
                                  onTap: () {
                                    Navigator.pop(context);
                                    if (isSuccess)
                                      Navigator.of(context)
                                          .popUntil((route) => route.isFirst);
                                  },
                                  child: Center(
                                    child: Text(
                                      "CONTINUE",
                                      style: TextStyle(
                                        color: buttonTextColor,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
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
        );
      },
    );
  }

  Widget _buildResultRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: const TextStyle(fontSize: 14, color: Colors.white70)),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Future<void> _fetchContacts() async {
    try {
      final contacts = await ContactsService.getContacts();
      if (mounted)
        setState(() {
          _contacts = contacts;
          _isLoadingContacts = false;
        });
    } catch (e) {
      if (mounted) setState(() => _isLoadingContacts = false);
    }
  }

  Future<void> _searchUser(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _searchError = '';
      });
      return;
    }
    setState(() {
      _isSearching = true;
      _searchError = '';
      _selectedUser = null;
    });
    try {
      final results = await ApiService.searchUsers(query.trim());
      final session = await SecureStorageService.getUserSession();
      final currentUserId = session?['userId'];
      setState(() {
        _searchResults =
            results.where((u) => u['id'] != currentUserId).toList();
        _isSearching = false;
        if (_searchResults.isEmpty)
          _searchError = 'No user found with that phone or email';
      });
    } catch (e) {
      setState(() {
        _isSearching = false;
        _searchError = 'Search failed. Please try again.';
        _searchResults = [];
      });
    }
  }

  void _onContinuePressed() {
    if (_selectedUser == null) return;
    _showSummaryDialog();
  }

  void _showSummaryDialog() {
    String displayName = 'They';
    if (_selectedUser != null) {
      displayName = (_selectedUser!['nickname'] as String? ?? '').isNotEmpty
          ? _selectedUser!['nickname']
          : (_selectedUser!['username'] as String? ?? 'They');
    }
    if (displayName.length > 12)
      displayName = '${displayName.substring(0, 10)}...';

    _remarkCtrl.text = 'Fund Transfer';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
              color: AppColors.getSurfaceColor(context),
              borderRadius: BorderRadius.circular(24)),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                        color: AppColors.primaryPink.withOpacity(0.1),
                        shape: BoxShape.circle),
                    child: Center(
                        child: Text(displayName.substring(0, 1).toUpperCase(),
                            style: const TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryPink)))),
                const SizedBox(height: 16),
                Text(displayName,
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.getTextPrimaryColor(context))),
                const SizedBox(height: 24),
                _buildBeautifulSummaryCard(displayName),
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('What\'s the transfer for?',
                      style: TextStyle(
                          fontSize: 14,
                          color: AppColors.getTextSecondaryColor(context),
                          fontWeight: FontWeight.w500)),
                ),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.getCardColor(context),
                    borderRadius: BorderRadius.circular(16),
                    border:
                        Border.all(color: AppColors.getDividerColor(context)),
                  ),
                  child: TextField(
                    controller: _remarkCtrl,
                    style: TextStyle(
                        color: AppColors.getTextPrimaryColor(context),
                        fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: 'e.g. Dinner, Rent...',
                      hintStyle: TextStyle(
                          color: AppColors.getTextSecondaryColor(context)
                              .withOpacity(0.5)),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                        child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: OutlinedButton.styleFrom(
                                side: BorderSide(
                                    color: AppColors.getDividerColor(context)),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24)),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14)),
                            child: Text('Cancel',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.getTextSecondaryColor(
                                        context))))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: ElevatedButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                              _verifyPinAndTransfer();
                            },
                            style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryPink,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24)),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                elevation: 0),
                            child: const Text('Confirm',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white)))),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _verifyPinAndTransfer() async {
    final hasPIN = await AuthService.hasPINSetup();
    if (!hasPIN) {
      final shouldSetup = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Security Verification'),
          content: const Text(
              'Please set up your payment PIN before transferring money.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel')),
            ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryPink),
                child: const Text('Set Up',
                    style: TextStyle(color: Colors.white))),
          ],
        ),
      );
      if (shouldSetup == true) {
        final success = await Navigator.push(
            context, MaterialPageRoute(builder: (_) => const PINSetupScreen()));
        if (success == true) _verifyPinAndTransfer();
      }
      return;
    }

    final verified = await verifyIdentity(
      context,
      reason: 'Confirm fund transfer',
    );
    if (verified) _executeTransfer();
  }

  Widget _buildBeautifulSummaryCard(String displayName) {
    final bool isSameCurrency = widget.sendCurrency == widget.receiveCurrency;
    final double grossReceive = widget.receiveAmount + widget.feeAmount;

    return Container(
      decoration: BoxDecoration(
          color: AppColors.getCardColor(context),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
              color: AppColors.getDividerColor(context).withOpacity(0.5)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 15,
                offset: const Offset(0, 5))
          ]),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
            decoration: BoxDecoration(
                color: AppColors.primaryPink.withOpacity(0.04),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24))),
            child: Column(
              children: [
                Text('You Send',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.getTextSecondaryColor(context))),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ClipOval(
                        child: Image.asset(
                            CurrencyData.getCurrencyFlag(widget.sendCurrency),
                            width: 20,
                            height: 20,
                            fit: BoxFit.cover)),
                    const SizedBox(width: 8),
                    Text(
                        '${widget.sendAmount.toStringAsFixed(2)} ${widget.sendCurrency}',
                        style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: AppColors.getTextPrimaryColor(context))),
                  ],
                ),
              ],
            ),
          ),
          Row(
              children: List.generate(
                  30,
                  (index) => Expanded(
                      child: Container(
                          color: index % 2 == 0
                              ? Colors.transparent
                              : AppColors.getDividerColor(context),
                          height: 1.5)))),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                if (!isSameCurrency) ...[
                  _summaryRow('Exchange Rate',
                      '1 ${widget.sendCurrency} = ${widget.exchangeRate.toStringAsFixed(4)} ${widget.receiveCurrency}',
                      icon: CupertinoIcons.arrow_right_arrow_left),
                  const SizedBox(height: 12),
                  _summaryRow('Gross Converted',
                      '${grossReceive.toStringAsFixed(2)} ${widget.receiveCurrency}',
                      icon: CupertinoIcons.money_dollar_circle),
                  const SizedBox(height: 12),
                ],
                _summaryRow(
                  isSameCurrency
                      ? 'Fee'
                      : 'Fee (${(widget.feeRate * 100).toStringAsFixed(1)}%)',
                  isSameCurrency
                      ? 'Free'
                      : '- ${widget.feeAmount.toStringAsFixed(2)} ${widget.receiveCurrency}',
                  icon: CupertinoIcons.doc_text,
                  valueColor:
                      isSameCurrency ? Colors.green : Colors.red.shade400,
                ),
                const SizedBox(height: 16),
                Divider(
                    color: AppColors.getDividerColor(context).withOpacity(0.5),
                    height: 1),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                        child: Text('$displayName Receives',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.getTextPrimaryColor(context)),
                            overflow: TextOverflow.ellipsis)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                          color: AppColors.primaryPink.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8)),
                      child: Text(
                          '${widget.receiveAmount.toStringAsFixed(2)} ${widget.receiveCurrency}',
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primaryPink)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value,
      {IconData? icon, Color? valueColor}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (icon != null) ...[
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(icon,
                    size: 13,
                    color: AppColors.getTextSecondaryColor(context)
                        .withOpacity(0.7)),
              ),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.getTextSecondaryColor(context))),
            ),
          ]),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 6,
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 2,
            overflow: TextOverflow.visible,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: valueColor ?? AppColors.getTextPrimaryColor(context)),
          ),
        ),
      ],
    );
  }

  Future<void> _executeTransfer() async {
    if (_selectedUser == null) return;
    setState(() => _isSending = true);

    try {
      final session = await SecureStorageService.getUserSession();
      if (session == null) throw Exception('Not logged in');

      final fromUserId = session['userId'] as int;
      final toUserId = _selectedUser!['id'] as int;

      // ── NEW: 发送前检查接收者是否有 receive_currency 钱包 ────────────────
      final toUserCurrencies = await ApiService.getUserCurrencies(toUserId);
      final hasReceiveCurrency = toUserCurrencies.any(
        (c) => c['currency_code'] == widget.receiveCurrency,
      );

      if (!hasReceiveCurrency) {
        setState(() => _isSending = false);
        _showCoolResult(
          isSuccess: false,
          title: 'Cannot Send',
          message:
              'Recipient doesn\'t have a ${widget.receiveCurrency} wallet. '
              'Ask them to add one first.',
        );
        return;
      }
      // ───────────────────────────────────────────────────────────────────────

      final displayName =
          (_selectedUser!['nickname'] as String? ?? '').isNotEmpty
              ? _selectedUser!['nickname']
              : (_selectedUser!['username'] as String? ?? '');

      final finalRemark = _remarkCtrl.text.trim().isEmpty
          ? 'Fund Transfer'
          : _remarkCtrl.text.trim();

      await ApiService.sendMoney(
        fromUserId: fromUserId,
        toUserId: toUserId,
        sendCurrency: widget.sendCurrency,
        receiveCurrency: widget.receiveCurrency,
        sendAmount: widget.sendAmount,
        receiveAmount: widget.receiveAmount,
        exchangeRate: widget.exchangeRate,
        description: finalRemark,
        feeAmount: 0,
      );

      if (mounted) {
        setState(() => _isSending = false);
        await NotificationService.showTransferNotification(
          isSuccess: true,
          currency: widget.sendCurrency,
          amount: widget.sendAmount.toStringAsFixed(2),
          recipientName: displayName,
        );
        _showCoolResult(
          isSuccess: true,
          title: 'Transfer Success',
          message:
              '${widget.sendCurrency} ${widget.sendAmount.toStringAsFixed(2)}',
          receiverName: displayName,
          remark: finalRemark,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSending = false);
        String cleanMessage = e
            .toString()
            .replaceFirst('Exception: ', '')
            .replaceFirst('Network error: ', '')
            .replaceFirst('HttpException: ', '');
        if (cleanMessage.contains('SocketException'))
          cleanMessage =
              'Unable to connect to the server. Please check your connection.';
        if (cleanMessage.isNotEmpty)
          cleanMessage =
              cleanMessage[0].toUpperCase() + cleanMessage.substring(1);
        _showCoolResult(
            isSuccess: false, title: 'Transfer Failed', message: cleanMessage);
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
            icon: Icon(CupertinoIcons.xmark,
                color: AppColors.getTextPrimaryColor(context)),
            onPressed: () => Navigator.pop(context)),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Where do you want\nto send?',
                  style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppColors.getTextPrimaryColor(context),
                      height: 1.2)),
              const SizedBox(height: 20),
              Container(
                height: 52,
                decoration: BoxDecoration(
                    color: AppColors.getCardColor(context),
                    borderRadius: BorderRadius.circular(28),
                    border:
                        Border.all(color: AppColors.getDividerColor(context))),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) {
                    if (v.length >= 3) _searchUser(v);
                    if (v.isEmpty)
                      setState(() {
                        _searchResults = [];
                        _selectedUser = null;
                        _searchError = '';
                      });
                  },
                  decoration: InputDecoration(
                      hintText: 'Search by phone or email',
                      prefixIcon: const Icon(CupertinoIcons.search),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 16)),
                ),
              ),
            ]),
          ),
          Expanded(
            child: _selectedUser != null
                ? _buildSelectedUser()
                : _searchCtrl.text.isNotEmpty
                    ? (_searchResults.isNotEmpty
                        ? _buildSearchResults()
                        : _searchError.isNotEmpty
                            ? _buildError()
                            : const SizedBox())
                    : _buildContactsList(),
          ),
          if (_selectedUser != null)
            SafeArea(
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                    child: SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                            onPressed: _isSending ? null : _onContinuePressed,
                            style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryPink,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(28)),
                                elevation: 0),
                            child: _isSending
                                ? const CircularProgressIndicator(
                                    color: Colors.white)
                                : const Text('Continue',
                                    style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white)))))),
        ],
      ),
    );
  }

  Widget _buildContactsList() {
    if (_isLoadingContacts)
      return const Center(
          child: CircularProgressIndicator(color: AppColors.primaryPink));
    if (_contacts.isEmpty) return _buildEmptyHint();
    final grouped = ContactsService.groupAlphabetically(_contacts);
    final sortedKeys = grouped.keys.toList()..sort();
    return ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        itemCount: sortedKeys.length,
        itemBuilder: (context, index) {
          final letter = sortedKeys[index];
          final letterContacts = grouped[letter]!;
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 12),
                    child: Text(letter,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.getTextSecondaryColor(context)))),
                ...letterContacts.map((c) => _buildUserTile(c))
              ]);
        });
  }

  Widget _buildSearchResults() => ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: _searchResults.length,
      itemBuilder: (_, i) => _buildUserTile(_searchResults[i]));

  Widget _buildUserTile(Map<String, dynamic> user) {
    final displayName = (user['nickname'] as String? ?? '').isNotEmpty
        ? user['nickname']
        : (user['username'] ?? '');
    return GestureDetector(
      onTap: () => setState(() => _selectedUser = user),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: AppColors.getCardColor(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.getDividerColor(context))),
        child: Row(children: [
          Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                  color: AppColors.primaryPink.withOpacity(0.1),
                  shape: BoxShape.circle),
              child: Center(
                  child: Text(
                      displayName.isNotEmpty
                          ? displayName[0].toUpperCase()
                          : '?',
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryPink)))),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(displayName,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.getTextPrimaryColor(context))),
                Text(user['email'] ?? '',
                    style: TextStyle(
                        fontSize: 13,
                        color: AppColors.getTextSecondaryColor(context)))
              ]))
        ]),
      ),
    );
  }

  Widget _buildSelectedUser() => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.primaryPink.withOpacity(0.03),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.primaryPink.withOpacity(0.5),
                  width: 2.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryPink.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                        color: AppColors.primaryPink.withOpacity(0.15),
                        shape: BoxShape.circle),
                    child: Center(
                      child: Text(
                        (_selectedUser!['username'] ?? '?')[0].toUpperCase(),
                        style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primaryPink),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedUser!['nickname']?.isNotEmpty == true
                              ? _selectedUser!['nickname']
                              : _selectedUser!['username'] ?? '',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.getTextPrimaryColor(context)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _selectedUser!['email'] ?? '',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppColors.getTextSecondaryColor(context)),
                        )
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedUser = null;
                        _searchCtrl.clear();
                        _searchResults = [];
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        CupertinoIcons.xmark,
                        size: 16,
                        color: Colors.red,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _buildError() => Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.person_search_rounded, size: 56, color: Colors.grey),
        const SizedBox(height: 16),
        Text(_searchError,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey))
      ]));

  Widget _buildEmptyHint() => Center(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
                color: AppColors.primaryPink.withOpacity(0.1),
                shape: BoxShape.circle),
            child: Icon(CupertinoIcons.person_add,
                size: 40, color: AppColors.primaryPink.withOpacity(0.6))),
        const SizedBox(height: 20),
        const Text('Search for a recipient',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        const Text('Enter phone or email to send money',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.grey))
      ]));
}
