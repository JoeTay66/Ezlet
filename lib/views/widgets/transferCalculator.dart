import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:fyptest1/data/currency.dart';
import 'package:fyptest1/services/currency_service.dart';
import 'package:fyptest1/data/app_colors.dart';

class TransferCalculator extends StatefulWidget {
  const TransferCalculator({super.key});

  @override
  State<TransferCalculator> createState() => _TransferCalculatorState();
}

class _TransferCalculatorState extends State<TransferCalculator> {
  String fromCurrency = 'USD';
  String toCurrency = 'MYR';
  double exchangeRate = 1.0;
  bool isCalculating = false;

  List<Map<String, dynamic>> historyFromDB = [];
  int? _selectedIndex;
  bool _isDragging = false;

  final TextEditingController fromController = TextEditingController();
  final TextEditingController toController = TextEditingController();
  final FocusNode fromFocusNode = FocusNode();
  final FocusNode toFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    fromController.text = "100";
    _updateConversion();
    fromFocusNode.addListener(() => setState(() {}));
    toFocusNode.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    fromController.dispose();
    toController.dispose();
    fromFocusNode.dispose();
    toFocusNode.dispose();
    super.dispose();
  }

  Future<void> _updateConversion() async {
    if (fromController.text.isEmpty) return;
    setState(() => isCalculating = true);

    try {
      double amount = double.tryParse(fromController.text) ?? 0;
      double result = await CurrencyService.calculateExchangeAmount(
          amount, fromCurrency, toCurrency);
      double rate = await CurrencyService.calculateExchangeAmount(
          1.0, fromCurrency, toCurrency);
      List<Map<String, dynamic>> history =
          await CurrencyService.getExchangeHistory(fromCurrency, toCurrency);

      if (!mounted) return;
      setState(() {
        toController.text = result.toStringAsFixed(2);
        exchangeRate = rate;
        if (history.isNotEmpty) {
          historyFromDB = List.from(history);
          historyFromDB[historyFromDB.length - 1] = {
            'rate': rate,
            'date': 'Today'
          };
        }
        isCalculating = false;
      });
    } catch (e) {
      debugPrint('❌ Update Error: $e');
      setState(() => isCalculating = false);
    }
  }

  void _swapCurrencies() {
    setState(() {
      String tempCurr = fromCurrency;
      fromCurrency = toCurrency;
      toCurrency = tempCurr;
      String tempAmt = fromController.text;
      fromController.text = toController.text;
      toController.text = tempAmt;
      _isDragging = false;
      _selectedIndex = null;
    });
    _updateConversion();
  }

  void _onDragUpdate(DragUpdateDetails details, double chartWidth) {
    if (historyFromDB.isEmpty) return;
    final dx = details.localPosition.dx.clamp(0.0, chartWidth);
    final idx = ((dx / chartWidth) * (historyFromDB.length - 1))
        .round()
        .clamp(0, historyFromDB.length - 1);
    setState(() => _selectedIndex = idx);
  }

  void _showPicker(
      String currentSelf, String currentOpposite, Function(String) onSelected) {
    final List<String> availableCurrencies =
        CurrencyData.getSupportedCurrencies()
            .where((c) => c != currentSelf && c != currentOpposite)
            .toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.6,
        decoration: BoxDecoration(
          color: AppColors.getSurfaceColor(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.getDividerColor(context).withOpacity(0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Select Currency',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.getTextPrimaryColor(context))),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: availableCurrencies.length,
                separatorBuilder: (context, index) => Divider(
                    color: AppColors.getDividerColor(context).withOpacity(0.3),
                    height: 1),
                itemBuilder: (context, index) {
                  final code = availableCurrencies[index];
                  return ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    leading: Container(
                      decoration:
                          BoxDecoration(shape: BoxShape.circle, boxShadow: [
                        BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 4,
                            offset: const Offset(0, 2))
                      ]),
                      child: ClipOval(
                          child: Image.asset(CurrencyData.getCurrencyFlag(code),
                              width: 34, height: 34, fit: BoxFit.cover)),
                    ),
                    title: Text(code,
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.getTextPrimaryColor(context))),
                    subtitle: Text(CurrencyData.getCurrencyName(code),
                        style: TextStyle(
                            fontSize: 12,
                            color: AppColors.getTextSecondaryColor(context))),
                    trailing: Icon(CupertinoIcons.chevron_right,
                        size: 16,
                        color: AppColors.getTextSecondaryColor(context)
                            .withOpacity(0.5)),
                    onTap: () {
                      onSelected(code);
                      Navigator.pop(context);
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          height: 550,
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              gradient: AppColors.getBackgroundGradient(context),
              borderRadius: BorderRadius.circular(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 图表部分保持原样...
              Expanded(
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 55,
                      top: 10,
                      bottom: 10,
                      child: GestureDetector(
                        onHorizontalDragStart: (_) =>
                            setState(() => _isDragging = true),
                        onHorizontalDragEnd: (_) => setState(() {
                          _isDragging = false;
                          _selectedIndex = null;
                        }),
                        onHorizontalDragUpdate: (details) {
                          final RenderBox? box =
                              context.findRenderObject() as RenderBox?;
                          if (box == null) return;
                          final chartWidth = box.size.width - 40 - 55;
                          _onDragUpdate(details, chartWidth);
                        },
                        child: CustomPaint(
                          painter: WisePainter(
                            data: historyFromDB
                                .map((e) => (e['rate'] as num).toDouble())
                                .toList(),
                            currentRate: exchangeRate,
                            color: AppColors.primaryPink,
                            selectedIndex: _selectedIndex,
                            isDragging: _isDragging,
                          ),
                          size: Size.infinite,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 0,
                      bottom: 0,
                      right: 0,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _buildYLabel(exchangeRate * 1.012),
                          _buildYLabel(exchangeRate, isBold: true),
                          _buildYLabel(exchangeRate * 0.988),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 日期标签...
              SizedBox(
                height: 20,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final chartWidth = constraints.maxWidth - 55;
                    final rightLabel = (_isDragging && _selectedIndex != null)
                        ? (historyFromDB[_selectedIndex!]['date']?.toString() ??
                            'Today')
                        : 'Today';
                    final leftLabel = historyFromDB.isNotEmpty
                        ? (historyFromDB.first['date']?.toString() ?? 'Apr 09')
                        : 'Apr 09';

                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                            left: 0,
                            child: Text(leftLabel,
                                style: TextStyle(
                                    fontSize: 14,
                                    color: AppColors.getTextSecondaryColor(
                                        context)))),
                        Positioned(
                          left: chartWidth,
                          child: FractionalTranslation(
                            translation: const Offset(-0.5, 0),
                            child: Text(rightLabel,
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: _isDragging
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                    color: _isDragging
                                        ? AppColors.primaryPink
                                        : AppColors.getTextSecondaryColor(
                                            context))),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Builder(builder: (context) {
                final displayRate = (_isDragging && _selectedIndex != null)
                    ? (historyFromDB[_selectedIndex!]['rate'] as num).toDouble()
                    : exchangeRate;
                return Text(
                    isCalculating
                        ? 'Calculating...'
                        : '1 $fromCurrency = ${displayRate.toStringAsFixed(4)} $toCurrency',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.getTextPrimaryColor(context)));
              }),
              const SizedBox(height: 20),

              // ── 输入框部分（修复了重复选择逻辑） ──
              Stack(
                children: [
                  Column(
                    children: [
                      _buildInput(fromController, fromCurrency, fromFocusNode,
                          toCurrency, (v) {
                        setState(() {
                          if (v == toCurrency) {
                            toCurrency = fromCurrency;
                          }
                          fromCurrency = v;
                        });
                        _updateConversion();
                      }),
                      const SizedBox(height: 20),
                      _buildInput(
                          toController, toCurrency, toFocusNode, fromCurrency,
                          (v) {
                        setState(() {
                          if (v == fromCurrency) {
                            fromCurrency = toCurrency;
                          }
                          toCurrency = v;
                        });
                        _updateConversion();
                      }, readOnly: true),
                    ],
                  ),
                  Positioned(
                    left: 0, right: 0, top: 60, // 调整了位置使居中
                    child: Center(
                      child: GestureDetector(
                        onTap: isCalculating ? null : _swapCurrencies,
                        child: Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: AppColors.getSwapButtonBackground(context),
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: AppColors.getSwapButtonBorder(context),
                                width: 2),
                          ),
                          child: Icon(CupertinoIcons.arrow_2_circlepath,
                              color: AppColors.getTextSecondaryColor(context),
                              size: 30),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildYLabel(double value, {bool isBold = false}) {
    return Text(value.toStringAsFixed(4),
        style: TextStyle(
            fontSize: 12,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
            color: isBold
                ? AppColors.getTextPrimaryColor(context)
                : AppColors.getTextSecondaryColor(context)));
  }

  // ── 修改了 _buildInput 接收 currentOpposite 参数 ──
  Widget _buildInput(
    TextEditingController ctrl,
    String curr,
    FocusNode fn,
    String currentOpposite, // 传入对方当前的币种
    Function(String) onCurrChanged, {
    bool readOnly = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.getCardColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: fn.hasFocus
                ? AppColors.primaryPink
                : AppColors.getBorderColor(context),
            width: fn.hasFocus ? 3 : 2),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextFormField(
              controller: ctrl,
              focusNode: fn,
              readOnly: readOnly,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))
              ],
              style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                  color: AppColors.getTextPrimaryColor(context)),
              decoration: const InputDecoration(
                  border: InputBorder.none, hintText: '0.00'),
              onChanged: (_) => _updateConversion(),
            ),
          ),
          GestureDetector(
            onTap: () => _showPicker(curr, currentOpposite, onCurrChanged),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                  color: AppColors.getDividerColor(context).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  ClipOval(
                      child: Image.asset(CurrencyData.getCurrencyFlag(curr),
                          width: 28, height: 28, fit: BoxFit.cover)),
                  const SizedBox(width: 8),
                  Text(curr,
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.getTextPrimaryColor(context))),
                  const Icon(CupertinoIcons.chevron_down, size: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── WisePainter（支持拖拽高亮 + tooltip）──
class WisePainter extends CustomPainter {
  final List<double> data;
  final double currentRate;
  final Color color;
  final int? selectedIndex;
  final bool isDragging;

  WisePainter({
    required this.data,
    required this.currentRate,
    required this.color,
    this.selectedIndex,
    this.isDragging = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    double mid = currentRate;
    double top = mid * 1.012;
    double bottom = mid * 0.988;
    double range = top - bottom;

    Offset getOffset(int i) {
      double x =
          data.length > 1 ? (i / (data.length - 1)) * size.width : size.width;
      double y = size.height - ((data[i] - bottom) / range) * size.height;
      return Offset(x, y.clamp(0.0, size.height));
    }

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    if (data.length > 1) {
      final path = Path();
      path.moveTo(getOffset(0).dx, getOffset(0).dy);

      for (int i = 0; i < data.length - 1; i++) {
        var p0 = getOffset(i);
        var p1 = getOffset(i + 1);
        double controlX = p0.dx + (p1.dx - p0.dx) / 2;
        path.cubicTo(controlX, p0.dy, controlX, p1.dy, p1.dx, p1.dy);
      }

      // 渐变填充
      final fillPath = Path.from(path)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
        fillPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withOpacity(0.15), Colors.transparent],
          ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
      );

      canvas.drawPath(path, paint);
    }

    // 末尾常驻点（Today）
    final lastPoint = getOffset(data.length - 1);
    canvas.drawCircle(lastPoint, 10, Paint()..color = color.withOpacity(0.1));
    canvas.drawCircle(
      lastPoint,
      4,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );

    // ── 拖拽时：竖线 + 高亮点 + tooltip ──
    if (isDragging && selectedIndex != null && selectedIndex! < data.length) {
      final selPoint = getOffset(selectedIndex!);

      // 竖线（虚线风格）
      canvas.drawLine(
        Offset(selPoint.dx, 0),
        Offset(selPoint.dx, size.height),
        Paint()
          ..color = color.withOpacity(0.4)
          ..strokeWidth = 1.5
          ..style = PaintingStyle.stroke,
      );

      // 外光晕
      canvas.drawCircle(selPoint, 14, Paint()..color = color.withOpacity(0.12));
      // 内实心点
      canvas.drawCircle(
        selPoint,
        6,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill,
      );

      // Tooltip
      final rate = data[selectedIndex!];
      final label = rate.toStringAsFixed(4);

      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      const padding = 8.0;
      final tooltipW = tp.width + padding * 2;
      final tooltipH = tp.height + padding * 2;

      double tooltipX = selPoint.dx - tooltipW / 2;
      double tooltipY = selPoint.dy - tooltipH - 14;

      // 防止超出边界
      tooltipX = tooltipX.clamp(0, size.width - tooltipW);
      if (tooltipY < 0) tooltipY = selPoint.dy + 14;

      final rr = RRect.fromRectAndRadius(
        Rect.fromLTWH(tooltipX, tooltipY, tooltipW, tooltipH),
        const Radius.circular(8),
      );
      canvas.drawRRect(rr, Paint()..color = color);
      tp.paint(canvas, Offset(tooltipX + padding, tooltipY + padding));
    }
  }

  @override
  bool shouldRepaint(WisePainter old) =>
      old.selectedIndex != selectedIndex ||
      old.isDragging != isDragging ||
      old.data != data ||
      old.currentRate != currentRate;
}
