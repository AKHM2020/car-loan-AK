import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'حاسبة أقساط السيارات',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF1F3864)),
        builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const CalcPage(),
      );
}

String fmt(double v) {
  final r = v.round();
  final s = r.abs().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  return r < 0 ? '-$s' : s;
}

String fmtPct(double v) {
  final s = v.toStringAsFixed(2);
  return s.replaceFirst(RegExp(r'\.?0+$'), '');
}

double? parseNum(String s) {
  s = s.trim();
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(String.fromCharCode(0x660 + i), '$i').replaceAll(String.fromCharCode(0x6F0 + i), '$i');
  }
  s = s.replaceAll('٫', '.').replaceAll(',', '').replaceAll('٬', '');
  if (s.isEmpty) return null;
  return double.tryParse(s);
}

class CalcPage extends StatefulWidget {
  const CalcPage({super.key});
  @override
  State<CalcPage> createState() => _CalcPageState();
}

class _CalcPageState extends State<CalcPage> {
  final car = TextEditingController();
  final price = TextEditingController();
  final bank = TextEditingController();
  final years = TextEditingController();
  final rate = TextEditingController();
  final down = TextEditingController();
  final markup = TextEditingController();
  bool downIsPercent = true;

  static const banks = ['بنك القاهرة', 'مصرف أبوظبي الإسلامي'];
  static const yearOpts = [1, 2, 3, 4, 5, 7];
  static const phone = '01226036529';

  @override
  void dispose() {
    for (final c in [car, price, bank, years, rate, down, markup]) {
      c.dispose();
    }
    super.dispose();
  }

  void clearAll() {
    setState(() {
      for (final c in [car, price, bank, years, rate, down, markup]) {
        c.clear();
      }
      downIsPercent = true;
    });
  }

  // ---- Calculation ----
  double? get basePrice => parseNum(price.text);
  double get mk => parseNum(markup.text) ?? 0;
  double? get yrs => parseNum(years.text);
  double get rt => parseNum(rate.text) ?? 0;
  double get downInput => parseNum(down.text) ?? 0;

  Map<String, double>? calc() {
    final p = basePrice, y = yrs;
    if (p == null || p <= 0 || y == null || y <= 0) return null;
    final after = p * (1 + mk / 100);
    final downVal = downIsPercent ? after * downInput / 100 : downInput;
    final downPct = downIsPercent ? downInput : (after > 0 ? downVal / after * 100 : 0.0);
    final finance = after - downVal;
    if (finance < 0) {
      return {'after': after, 'down': downVal, 'downPct': downPct, 'invalid': 1};
    }
    final interest = finance * (rt / 100) * y;
    final installTotal = finance + interest;
    final monthly = installTotal / (y * 12);
    return {
      'after': after,
      'down': downVal,
      'downPct': downPct,
      'finance': finance,
      'interest': interest,
      'monthly': monthly,
      'total': downVal + installTotal,
      'invalid': 0,
    };
  }

  String yearsLabel(double y) {
    final s = y == y.roundToDouble() ? y.round().toString() : fmtPct(y);
    return s == '1' ? 'سنة' : (s == '2' ? 'سنتين' : '$s سنوات');
  }

  String message(Map<String, double> r) {
    final b = StringBuffer();
    if (car.text.trim().isNotEmpty) b.writeln('🚗 ${car.text.trim()}');
    if (bank.text.trim().isNotEmpty) b.writeln('🏦 ${bank.text.trim()}');
    b.writeln('💰 السعر: ${fmt(r['after']!)} جنيه');
    b.writeln('✅ المقدم (${fmtPct(r['downPct']!)}%): ${fmt(r['down']!)} جنيه');
    b.writeln('⏳ المدة: ${yearsLabel(yrs!)}');
    b.writeln('📆 القسط الشهري: ${fmt(r['monthly']!)} جنيه');
    b.writeln('🧾 إجمالي السعر: ${fmt(r['total']!)} جنيه');
    b.writeln();
    b.write('ابو زيد للسيارات 📞 $phone');
    return b.toString();
  }

  Future<void> copyMsg(String m) async {
    await Clipboard.setData(ClipboardData(text: m));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('تم النسخ')));
  }

  Future<void> sendWhatsApp(String m) async {
    final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(m)}');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر فتح واتساب')));
    }
  }

  // ---- UI ----
  Widget field(TextEditingController c, String label,
      {bool number = false, String? suffix, String? hint, Widget? helper}) {
    return TextField(
      controller: c,
      onChanged: (_) => setState(() {}),
      keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: suffix,
        border: const OutlineInputBorder(),
        helper: helper,
      ),
    );
  }

  Widget row(String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(k),
          Text(v, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final r = calc();
    final theme = Theme.of(context);
    final valid = r != null && r['invalid'] == 0;
    final after = r?['after'];

    Widget? downHelper;
    if (r != null) {
      downHelper = Text(downIsPercent
          ? '= ${fmt(r['down']!)} جنيه'
          : '= ${fmtPct(r['downPct']!)}% من السعر');
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('حاسبة أقساط السيارات'),
        centerTitle: true,
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: theme.colorScheme.onPrimary,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            field(car, 'اسم السيارة'),
            const SizedBox(height: 12),
            field(price, 'السعر الأساسي للسيارة', number: true, suffix: 'جنيه',
                helper: basePrice != null ? Text(fmt(basePrice!)) : null),
            const SizedBox(height: 12),
            field(bank, 'اسم البنك'),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final b in banks)
                  ActionChip(label: Text(b), onPressed: () => setState(() => bank.text = b)),
              ],
            ),
            const SizedBox(height: 12),
            const Text('عدد السنين'),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final y in yearOpts)
                  ChoiceChip(
                    label: Text('$y'),
                    selected: yrs == y.toDouble(),
                    onSelected: (_) => setState(() => years.text = '$y'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            field(years, 'أو اكتب عدد السنين', number: true, suffix: 'سنة'),
            const SizedBox(height: 12),
            field(rate, 'نسبة الفائدة السنوية', number: true, suffix: '%', hint: 'مثال: 7.5 أو 0'),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text('المقدم', style: TextStyle(fontWeight: FontWeight.bold)),
                const Spacer(),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('نسبة %')),
                    ButtonSegment(value: false, label: Text('قيمة مادية')),
                  ],
                  selected: {downIsPercent},
                  onSelectionChanged: (s) => setState(() {
                    downIsPercent = s.first;
                    down.clear();
                  }),
                ),
              ],
            ),
            const SizedBox(height: 8),
            field(down, downIsPercent ? 'نسبة المقدم' : 'مبلغ المقدم',
                number: true,
                suffix: downIsPercent ? '%' : 'جنيه',
                hint: downIsPercent ? 'مثال: 30 أو 40 أو 50' : null,
                helper: downHelper),
            const SizedBox(height: 12),
            field(markup, 'نسبة الزيادة على سعر السيارة (اختياري)', number: true, suffix: '%'),
            const SizedBox(height: 16),
            if (r != null && r['invalid'] == 1)
              Card(
                color: theme.colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '⚠️ المقدم (${fmt(r['down']!)}) أكبر من السعر بعد الزيادة (${fmt(after!)}). راجع المقدم.',
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                ),
              ),
            if (r != null && valid) ...[
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(children: [
                    const Text('القسط الشهري'),
                    Text(
                      '${fmt(r['monthly']!)} جنيه',
                      style: theme.textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.bold, color: theme.colorScheme.primary),
                    ),
                    const Divider(height: 24),
                    row('السعر بعد الزيادة', '${fmt(r['after']!)} جنيه'),
                    row('قيمة المقدم', '${fmt(r['down']!)} جنيه (${fmtPct(r['downPct']!)}%)'),
                    row('مبلغ التمويل', '${fmt(r['finance']!)} جنيه'),
                    row('إجمالي الفائدة', '${fmt(r['interest']!)} جنيه'),
                    const Divider(height: 20),
                    row('إجمالي سعر السيارة', '${fmt(r['total']!)} جنيه', bold: true),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                color: const Color(0xFFE2EFDA),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: SizedBox(
                    width: double.infinity,
                    child: Text(message(r), style: const TextStyle(color: Colors.black87, height: 1.5)),
                  ),
                ),
              ),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => copyMsg(message(r)),
                    icon: const Icon(Icons.copy),
                    label: const Text('نسخ العرض'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => sendWhatsApp(message(r)),
                    icon: const Icon(Icons.send),
                    label: const Text('إرسال واتساب'),
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF25D366)),
                  ),
                ),
              ]),
            ],
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: clearAll,
              icon: const Icon(Icons.refresh),
              label: const Text('مسح الحقول'),
            ),
          ],
        ),
      ),
    );
  }
}
