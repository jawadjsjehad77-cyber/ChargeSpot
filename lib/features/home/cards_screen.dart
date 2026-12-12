// ignore_for_file: deprecated_member_use, curly_braces_in_flow_control_structures
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/services/app_repository.dart';
import '../../core/theme/app_theme.dart';

class _CardNumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final limited = digits.length > 16 ? digits.substring(0, 16) : digits;
    final buffer = StringBuffer();
    for (var i = 0; i < limited.length; i++) {
      if (i > 0 && i % 4 == 0) buffer.write(' ');
      buffer.write(limited[i]);
    }
    final text = buffer.toString();
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

class CardsScreen extends StatefulWidget {
  const CardsScreen({super.key});
  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen> {
  late Future<List<Map<String, dynamic>>> _cards;
  @override
  void initState() { super.initState(); _reload(); }
  void _reload() => _cards = AppRepository().paymentMethods();

  bool _luhn(String digits) {
    var sum = 0;
    var alternate = false;
    for (var i = digits.length - 1; i >= 0; i--) {
      var n = int.parse(digits[i]);
      if (alternate) { n *= 2; if (n > 9) n -= 9; }
      sum += n;
      alternate = !alternate;
    }
    return sum % 10 == 0;
  }

  Future<void> _addCard() async {
    final number = TextEditingController();
    final holder = TextEditingController();
    final month = TextEditingController();
    final year = TextEditingController();
    final cvc = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add a card'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: holder,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Cardholder name'),
                validator: (v) => (v == null || v.trim().length < 2) ? 'Enter cardholder name' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: number,
                keyboardType: TextInputType.number,
                inputFormatters: [_CardNumberFormatter()],
                maxLength: 19,
                decoration: const InputDecoration(labelText: 'Card number', counterText: ''),
                validator: (v) {
                  final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                  return digits.length != 16 || !_luhn(digits) ? 'Enter exactly 16 valid digits' : null;
                },
              ),
              const SizedBox(height: 10),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: TextFormField(
                  controller: month,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                  decoration: const InputDecoration(labelText: 'MM'),
                  validator: (v) {
                    final value = int.tryParse(v ?? '');
                    return !RegExp(r'^\d{2}$').hasMatch(v ?? '') || value == null || value < 1 || value > 12
                        ? 'Use 01–12' : null;
                  },
                )),
                const SizedBox(width: 8),
                Expanded(child: TextFormField(
                  controller: year,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                  decoration: const InputDecoration(labelText: 'YY'),
                  validator: (v) {
                    if (!RegExp(r'^\d{2}$').hasMatch(v ?? '')) return 'YY';
                    final fullYear = 2000 + int.parse(v!);
                    final expMonth = int.tryParse(month.text) ?? 0;
                    return fullYear < DateTime.now().year ||
                        (fullYear == DateTime.now().year && expMonth < DateTime.now().month)
                        ? 'Expired' : null;
                  },
                )),
                const SizedBox(width: 8),
                Expanded(child: TextFormField(
                  controller: cvc,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                  decoration: const InputDecoration(labelText: 'CVC', hintText: '3 digits'),
                  validator: (v) => RegExp(r'^\d{3}
              ]),
              const SizedBox(height: 8),
              const Text(
                'Demo payment form only. No real charge is made. Full card number and CVC are validated on this device and never stored.',
                style: TextStyle(color: AppTheme.muted, fontSize: 11),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, formKey.currentState?.validate() ?? false), child: const Text('Save demo card')),
        ],
      ),
    );
    if (saved == true) {
      final digits = number.text.replaceAll(RegExp(r'\D'), '');
      final expMonth = int.parse(month.text);
      final expYear = 2000 + int.parse(year.text);
      final brand = digits.startsWith('4') ? 'Visa' : (digits.startsWith('5') || digits.startsWith('2') ? 'Mastercard' : 'Card');
      try {
        await AppRepository().addDemoPaymentMethod(
          brand: brand,
          last4: digits.substring(digits.length - 4),
          month: expMonth,
          year: expYear,
        );
        if (mounted) setState(_reload);
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save demo card: $e')));
      }
    }
    number.dispose();
    holder.dispose();
    month.dispose();
    year.dispose();
    cvc.dispose();
  }

  Future<void> _remove(String id) async {
    await AppRepository().deletePaymentMethod(id);
    if (mounted) setState(_reload);
  }

  Widget _addCardButton() => Container(
    decoration: BoxDecoration(
      boxShadow: [BoxShadow(color: AppTheme.greenDark.withOpacity(.22), blurRadius: 14, offset: const Offset(0, 5))],
      borderRadius: BorderRadius.circular(14),
    ),
    child: FilledButton.icon(onPressed: _addCard, icon: const Icon(Icons.add_card), label: const Text('Add a card')),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Payment cards'), centerTitle: true),
    body: RefreshIndicator(
      onRefresh: () async { setState(_reload); await _cards; },
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _cards,
        builder: (context, s) {
          if (s.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (s.hasError) return Center(child: Text('Unable to load cards: ${s.error}'));
          final cards = s.data ?? [];
          if (cards.isEmpty) return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const SizedBox(height: 120),
              const Icon(Icons.credit_card, size: 62, color: AppTheme.green),
              const SizedBox(height: 18),
              Center(child: _addCardButton()),
            ],
          );
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              _addCardButton(),
              const SizedBox(height: 14),
              ...cards.map((card) => Card(child: ListTile(
                leading: const Icon(Icons.credit_card, color: AppTheme.greenDark, size: 30),
                title: Text('${card['brand'] ?? 'Card'}  •••• ${card['last4'] ?? '----'}'),
                subtitle: Text('Expires ${card['exp_month']}/${card['exp_year']} · Demo'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: AppTheme.danger),
                  onPressed: () => _remove(card['id'].toString()),
                ),
              ))),
            ],
          );
        },
      ),
    ),
  );
}
).hasMatch(v ?? '') ? null : 'Enter exactly 3 digits',
                )),
              ]),
              const SizedBox(height: 8),
              const Text(
                'Demo payment form only. No real charge is made. Full card number and CVC are validated on this device and never stored.',
                style: TextStyle(color: AppTheme.muted, fontSize: 11),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, formKey.currentState?.validate() ?? false), child: const Text('Save demo card')),
        ],
      ),
    );
    if (saved == true) {
      final digits = number.text.replaceAll(RegExp(r'\D'), '');
      final expMonth = int.parse(month.text);
      final expYear = 2000 + int.parse(year.text);
      final brand = digits.startsWith('4') ? 'Visa' : (digits.startsWith('5') || digits.startsWith('2') ? 'Mastercard' : 'Card');
      try {
        await AppRepository().addDemoPaymentMethod(
          brand: brand,
          last4: digits.substring(digits.length - 4),
          month: expMonth,
          year: expYear,
        );
        if (mounted) setState(_reload);
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save demo card: $e')));
      }
    }
    number.dispose();
    holder.dispose();
    month.dispose();
    year.dispose();
    cvc.dispose();
  }

  Future<void> _remove(String id) async {
    await AppRepository().deletePaymentMethod(id);
    if (mounted) setState(_reload);
  }

  Widget _addCardButton() => Container(
    decoration: BoxDecoration(
      boxShadow: [BoxShadow(color: AppTheme.greenDark.withOpacity(.22), blurRadius: 14, offset: const Offset(0, 5))],
      borderRadius: BorderRadius.circular(14),
    ),
    child: FilledButton.icon(onPressed: _addCard, icon: const Icon(Icons.add_card), label: const Text('Add a card')),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Payment cards'), centerTitle: true),
    body: RefreshIndicator(
      onRefresh: () async { setState(_reload); await _cards; },
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _cards,
        builder: (context, s) {
          if (s.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (s.hasError) return Center(child: Text('Unable to load cards: ${s.error}'));
          final cards = s.data ?? [];
          if (cards.isEmpty) return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const SizedBox(height: 120),
              const Icon(Icons.credit_card, size: 62, color: AppTheme.green),
              const SizedBox(height: 18),
              Center(child: _addCardButton()),
            ],
          );
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              _addCardButton(),
              const SizedBox(height: 14),
              ...cards.map((card) => Card(child: ListTile(
                leading: const Icon(Icons.credit_card, color: AppTheme.greenDark, size: 30),
                title: Text('${card['brand'] ?? 'Card'}  •••• ${card['last4'] ?? '----'}'),
                subtitle: Text('Expires ${card['exp_month']}/${card['exp_year']} · Demo'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: AppTheme.danger),
                  onPressed: () => _remove(card['id'].toString()),
                ),
              ))),
            ],
          );
        },
      ),
    ),
  );
}
).hasMatch(v ?? '') ? null : 'Enter exactly 3 digits',
                )),
              ]),
              const SizedBox(height: 8),
              const Text(
                'Demo payment form only. No real charge is made. Full card number and CVC are validated on this device and never stored.',
                style: TextStyle(color: AppTheme.muted, fontSize: 11),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, formKey.currentState?.validate() ?? false), child: const Text('Save demo card')),
        ],
      ),
    );
    if (saved == true) {
      final digits = number.text.replaceAll(RegExp(r'\D'), '');
      final expMonth = int.parse(month.text);
      final expYear = 2000 + int.parse(year.text);
      final brand = digits.startsWith('4') ? 'Visa' : (digits.startsWith('5') || digits.startsWith('2') ? 'Mastercard' : 'Card');
      try {
        await AppRepository().addDemoPaymentMethod(
          brand: brand,
          last4: digits.substring(digits.length - 4),
          month: expMonth,
          year: expYear,
        );
        if (mounted) setState(_reload);
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save demo card: $e')));
      }
    }
    number.dispose();
    holder.dispose();
    month.dispose();
    year.dispose();
    cvc.dispose();
  }

  Future<void> _remove(String id) async {
    await AppRepository().deletePaymentMethod(id);
    if (mounted) setState(_reload);
  }

  Widget _addCardButton() => Container(
    decoration: BoxDecoration(
      boxShadow: [BoxShadow(color: AppTheme.greenDark.withOpacity(.22), blurRadius: 14, offset: const Offset(0, 5))],
      borderRadius: BorderRadius.circular(14),
    ),
    child: FilledButton.icon(onPressed: _addCard, icon: const Icon(Icons.add_card), label: const Text('Add a card')),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Payment cards'), centerTitle: true),
    body: RefreshIndicator(
      onRefresh: () async { setState(_reload); await _cards; },
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _cards,
        builder: (context, s) {
          if (s.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (s.hasError) return Center(child: Text('Unable to load cards: ${s.error}'));
          final cards = s.data ?? [];
          if (cards.isEmpty) return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const SizedBox(height: 120),
              const Icon(Icons.credit_card, size: 62, color: AppTheme.green),
              const SizedBox(height: 18),
              Center(child: _addCardButton()),
            ],
          );
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              _addCardButton(),
              const SizedBox(height: 14),
              ...cards.map((card) => Card(child: ListTile(
                leading: const Icon(Icons.credit_card, color: AppTheme.greenDark, size: 30),
                title: Text('${card['brand'] ?? 'Card'}  •••• ${card['last4'] ?? '----'}'),
                subtitle: Text('Expires ${card['exp_month']}/${card['exp_year']} · Demo'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: AppTheme.danger),
                  onPressed: () => _remove(card['id'].toString()),
                ),
              ))),
            ],
          );
        },
      ),
    ),
  );
}
).hasMatch(v ?? '') ? null : 'Enter exactly 3 digits',
                )),
              ]),
              const SizedBox(height: 8),
              const Text(
                'Demo payment form only. No real charge is made. Full card number and CVC are validated on this device and never stored.',
                style: TextStyle(color: AppTheme.muted, fontSize: 11),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, formKey.currentState?.validate() ?? false), child: const Text('Save demo card')),
        ],
      ),
    );
    if (saved == true) {
      final digits = number.text.replaceAll(RegExp(r'\D'), '');
      final expMonth = int.parse(month.text);
      final expYear = 2000 + int.parse(year.text);
      final brand = digits.startsWith('4') ? 'Visa' : (digits.startsWith('5') || digits.startsWith('2') ? 'Mastercard' : 'Card');
      try {
        await AppRepository().addDemoPaymentMethod(
          brand: brand,
          last4: digits.substring(digits.length - 4),
          month: expMonth,
          year: expYear,
        );
        if (mounted) setState(_reload);
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save demo card: $e')));
      }
    }
    number.dispose();
    holder.dispose();
    month.dispose();
    year.dispose();
    cvc.dispose();
  }

  Future<void> _remove(String id) async {
    await AppRepository().deletePaymentMethod(id);
    if (mounted) setState(_reload);
  }

  Widget _addCardButton() => Container(
    decoration: BoxDecoration(
      boxShadow: [BoxShadow(color: AppTheme.greenDark.withOpacity(.22), blurRadius: 14, offset: const Offset(0, 5))],
      borderRadius: BorderRadius.circular(14),
    ),
    child: FilledButton.icon(onPressed: _addCard, icon: const Icon(Icons.add_card), label: const Text('Add a card')),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Payment cards'), centerTitle: true),
    body: RefreshIndicator(
      onRefresh: () async { setState(_reload); await _cards; },
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _cards,
        builder: (context, s) {
          if (s.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (s.hasError) return Center(child: Text('Unable to load cards: ${s.error}'));
          final cards = s.data ?? [];
          if (cards.isEmpty) return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const SizedBox(height: 120),
              const Icon(Icons.credit_card, size: 62, color: AppTheme.green),
              const SizedBox(height: 18),
              Center(child: _addCardButton()),
            ],
          );
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              _addCardButton(),
              const SizedBox(height: 14),
              ...cards.map((card) => Card(child: ListTile(
                leading: const Icon(Icons.credit_card, color: AppTheme.greenDark, size: 30),
                title: Text('${card['brand'] ?? 'Card'}  •••• ${card['last4'] ?? '----'}'),
                subtitle: Text('Expires ${card['exp_month']}/${card['exp_year']} · Demo'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: AppTheme.danger),
                  onPressed: () => _remove(card['id'].toString()),
                ),
              ))),
            ],
          );
        },
      ),
    ),
  );
}
