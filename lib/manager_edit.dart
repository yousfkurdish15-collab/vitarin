// manager_edit.dart
// دەستکاریکردنی گشتی بۆ بەڕێوەبەر (بڕیاری خاوەن ٢٠٢٦-١٢-٢٩: لە هەر بەشێک دەستکاری و سڕینەوە، تەنها بەڕێوەبەر).
// هەر دۆکیومێنتێک دەکاتەوە: نووسین، ژمارە، بەڵێ/نەخێر، کات، لیست و بەشە ناوەکییەکان.
// وێنە و دەنگ وەک خۆیان دەمێننەوە. هەر گۆڕانکارییەک لە تۆماری کردارەکاندا دەنووسرێت.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'app_store.dart';
import 'firebase_service.dart';
import 'tr.dart';

const Color _teal = Color(0xFF2C7A7B);

// ناوی کوردی بۆ خانە باوەکان (ئەوانی تر بە ناوی خۆیان دەردەکەون)
const Map<String, String> _labels = {
  'name': 'ناو', 'patientName': 'ناوی نەخۆش', 'staffName': 'ناوی ستاف', 'phone': 'ژمارەی تەلەفۆن',
  'patientPhone': 'ژمارەی نەخۆش', 'age': 'تەمەن', 'gender': 'ڕەگەز', 'bloodGroup': 'گرووپی خوێن',
  'address': 'ناونیشان', 'location': 'شوێن (GPS)', 'homeLocation': 'شوێنی ماڵ', 'note': 'تێبینی',
  'notes': 'تێبینییەکان', 'status': 'دۆخ', 'service': 'خزمەتگوزاری', 'services': 'خزمەتگوزارییەکان',
  'labTests': 'فەحسەکان', 'total': 'کۆی گشتی', 'received': 'وەرگیراو', 'discount': 'داشکاندن',
  'discountReason': 'هۆکاری داشکاندن', 'amount': 'بڕ', 'price': 'نرخ', 'items': 'خاڵەکان',
  'category': 'جۆر', 'date': 'بەروار', 'reason': 'هۆکار', 'text': 'دەق', 'answer': 'وەڵام',
  'title': 'ناونیشان', 'body': 'ناوەڕۆک', 'month': 'مانگ', 'net': 'کۆتایی', 'paid': 'پێدرا',
  'vitals': 'پێوانەکان', 'procedures': 'کردارەکان', 'medications': 'دەرمانەکان', 'followUp': 'بەدواداچوون',
  'appointmentAt': 'کاتی سەردان', 'readyAt': 'کاتی ئامادەبوون', 'chronicDiseases': 'نەخۆشییە درێژخایەنەکان',
  'allergies': 'هەستیاری', 'results': 'ئەنجامەکان', 'rows': 'ئەنجامەکان', 'value': 'ئەنجام', 'unit': 'یەکە',
  'range': 'ئاستی ئاسایی', 'flag': 'نیشانە', 'patientNote': 'تێبینی بۆ نەخۆش', 'code': 'کۆد',
  'receiptNo': 'ژمارەی واسڵ', 'method': 'شێوازی پارەدان', 'sectionNotes': 'تێبینی بەشەکان',
  'dayNumber': 'ژمارەی ڕۆژ', 'staffRole': 'ڕۆڵی ستاف', 'role': 'ڕۆڵ', 'email': 'ئیمەیڵ',
  'etaMinutes': 'کاتی گەیشتن (خولەک)', 'message': 'نامە', 'rejectReason': 'هۆکاری ڕەتکردنەوە',
  'lateReason': 'هۆکاری دواکەوتن', 'doctorNotes': 'تێبینی دکتۆر', 'relation': 'پەیوەندی', 'active': 'چالاک',
  'archived': 'ئەرشیف', 'blocked': 'بلۆک', 'patientCanView': 'نەخۆش دەیبینێت', 'activeCare': 'فایلی چالاک',
  'createdAt': 'کاتی دروستکردن', 'closedAt': 'کاتی داخستن', 'percent': 'ڕێژە', 'share': 'بەش',
  'sbp': 'پەستانی سەرەوە', 'dbp': 'پەستانی خوارەوە', 'pulse': 'لێدانی دڵ', 'temp': 'پلەی گەرمی',
  'spo2': 'ئۆکسجین', 'sugar': 'شەکر', 'resp': 'هەناسە', 'dose': 'بڕ', 'time': 'کات', 'times': 'کاتەکان',
  'days': 'ڕۆژەکان', 'kind': 'جۆر', 'source': 'سەرچاوە', 'km': 'کیلۆمەتر',
};

// خانە تەکنیکییەکان: دەستکاری نەکرێن (پەیوەندی نێوان بەشەکان تێک دەچێت)
bool _technical(String k) =>
    k == 'id' || k.endsWith('Uid') || k.endsWith('Id') || k.endsWith('Ids') || k == 'uid' ||
    k == 'retainUntil' || k == 'subjectKey' || k == 'refId' || k == 'enteredBy' || k == 'managerUid';

String fieldLabel(String k) => tr(_labels[k] ?? k);

class ManagerEditButton extends StatelessWidget {
  final DocumentReference<Map<String, dynamic>> ref;
  final String what;
  final VoidCallback? onDone;
  const ManagerEditButton({super.key, required this.ref, required this.what, this.onDone});

  @override
  Widget build(BuildContext context) => IconButton(
        icon: const Icon(Icons.edit, color: _teal),
        tooltip: tr('دەستکاری'),
        onPressed: () async {
          final changed = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => ManagerEditScreen(ref: ref, what: what)));
          if (changed == true) onDone?.call();
        },
      );
}

class ManagerEditScreen extends StatefulWidget {
  final DocumentReference<Map<String, dynamic>> ref;
  final String what;
  const ManagerEditScreen({super.key, required this.ref, required this.what});
  @override
  State<ManagerEditScreen> createState() => _ManagerEditScreenState();
}

class _ManagerEditScreenState extends State<ManagerEditScreen> {
  Map<String, dynamic>? _orig;
  Map<String, dynamic> _data = {};
  bool _saving = false;
  bool _showTech = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.ref.get().then((d) {
      if (!mounted) return;
      setState(() {
        _orig = d.data() ?? {};
        _data = _deepCopy(_orig!) as Map<String, dynamic>;
      });
    }).catchError((e) {
      if (mounted) setState(() => _error = '$e');
    });
  }

  static dynamic _deepCopy(dynamic v) {
    if (v is Map) return {for (final e in v.entries) e.key.toString(): _deepCopy(e.value)};
    if (v is List) return [for (final x in v) _deepCopy(x)];
    return v;
  }

  static bool _same(dynamic a, dynamic b) {
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final k in a.keys) {
        if (!b.containsKey(k) || !_same(a[k], b[k])) return false;
      }
      return true;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_same(a[i], b[i])) return false;
      }
      return true;
    }
    if (a is Blob && b is Blob) return identical(a, b) || a.bytes.length == b.bytes.length;
    return a == b;
  }

  Future<void> _save() async {
    final changes = <String, dynamic>{};
    for (final k in _data.keys) {
      if (!_same(_data[k], _orig![k])) changes[k] = _data[k];
    }
    if (changes.isEmpty) {
      Navigator.pop(context, false);
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.ref.update(changes);
      await FirebaseService.audit('دەستکاری ${widget.what}', changes.keys.map(fieldLabel).join('، '), targetId: widget.ref.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('پاشەکەوت کرا ✓')), backgroundColor: Colors.green));
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red));
    }
  }

  // یەک خانە (بە دووبارەبوونەوە بۆ بەشە ناوەکییەکان)
  Widget _field(String key, dynamic value, void Function(dynamic) set, {int depth = 0}) {
    final label = fieldLabel(key);
    if (value is Blob) {
      return ListTile(dense: true, leading: const Icon(Icons.image, color: Colors.grey), title: Text(label), subtitle: Text(tr('وێنە / دەنگ (وەک خۆی دەمێنێت)')));
    }
    if (value is GeoPoint || value is DocumentReference || value is FieldValue) {
      return ListTile(dense: true, title: Text(label), subtitle: Text('$value'));
    }
    if (value is bool) {
      return SwitchListTile(dense: true, title: Text(label), value: value, activeThumbColor: _teal, onChanged: (v) => setState(() => set(v)));
    }
    if (value is Timestamp) {
      return ListTile(
        dense: true,
        title: Text(label),
        subtitle: Text(AppStore.formatTimestamp(value)),
        trailing: const Icon(Icons.edit_calendar, color: _teal),
        onTap: () async {
          final cur = value.toDate();
          final d = await showDatePicker(context: context, initialDate: cur, firstDate: DateTime(2020), lastDate: DateTime(2035));
          if (d == null || !mounted) return;
          final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(cur));
          setState(() => set(Timestamp.fromDate(DateTime(d.year, d.month, d.day, t?.hour ?? cur.hour, t?.minute ?? cur.minute))));
        },
      );
    }
    if (value is Map) {
      final m = value as Map<String, dynamic>;
      return Card(
        color: depth.isEven ? const Color(0xFFF7FAFC) : Colors.white,
        child: ExpansionTile(
          title: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          childrenPadding: const EdgeInsets.symmetric(horizontal: 8),
          children: [
            for (final k in m.keys.toList())
              if (_showTech || !_technical(k)) _field(k, m[k], (v) => m[k] = v, depth: depth + 1),
          ],
        ),
      );
    }
    if (value is List && value.isNotEmpty && value.every((x) => x is Map)) {
      final l = value;
      return Card(
        color: depth.isEven ? const Color(0xFFF7FAFC) : Colors.white,
        child: ExpansionTile(
          title: Text('$label (${l.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
          childrenPadding: const EdgeInsets.symmetric(horizontal: 8),
          children: [
            for (var i = 0; i < l.length; i++)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: _field('${i + 1}', l[i], (v) => l[i] = v, depth: depth + 1)),
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                  tooltip: tr('لابردن'),
                  onPressed: () => setState(() => l.removeAt(i)),
                ),
              ]),
          ],
        ),
      );
    }
    if (value is List) {
      // لیستی ساکار: بە کۆما جیا دەکرێتەوە
      final isNum = value.isNotEmpty && value.every((x) => x is num);
      return _TextFieldRow(
        label: '$label ${tr('(بە کۆما جیا بکەرەوە)')}',
        initial: value.join('، '),
        onChanged: (t) => set(t
            .split(RegExp(r'[،,]'))
            .map((x) => x.trim())
            .where((x) => x.isNotEmpty)
            .map((x) => isNum ? (num.tryParse(AppStore.normalizeDigits(x)) ?? x) : x)
            .toList()),
      );
    }
    if (value is num) {
      return _TextFieldRow(
        label: label,
        initial: value.toString(),
        number: true,
        onChanged: (t) {
          final n = num.tryParse(AppStore.normalizeDigits(t.trim()).replaceAll(',', ''));
          if (n != null) set(n);
        },
      );
    }
    return _TextFieldRow(label: label, initial: value?.toString() ?? '', onChanged: (t) => set(t));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: _teal,
        foregroundColor: Colors.white,
        title: Text(tr('دەستکاری {0}', [tr(widget.what)])),
        actions: [
          IconButton(
            tooltip: tr('پیشاندانی خانە تەکنیکییەکان'),
            icon: Icon(_showTech ? Icons.visibility_off : Icons.visibility),
            onPressed: () => setState(() => _showTech = !_showTech),
          ),
        ],
      ),
      body: _error != null
          ? Center(child: Text(tr('هەڵە: {0}', [_error])))
          : _orig == null
              ? const Center(child: CircularProgressIndicator(color: _teal))
              : ListView(padding: const EdgeInsets.all(12), children: [
                  Text(tr('هەر خانەیەک بگۆڕە و «پاشەکەوت» لێبدە. تەنها بەڕێوەبەر ئەم شاشەیە دەبینێت.'), style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 8),
                  for (final k in (_data.keys.toList()..sort((a, b) => fieldLabel(a).compareTo(fieldLabel(b)))))
                    if (_showTech || !_technical(k)) _field(k, _data[k], (v) => _data[k] = v),
                  const SizedBox(height: 80),
                ]),
      floatingActionButton: _orig == null
          ? null
          : FloatingActionButton.extended(
              backgroundColor: Colors.green,
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save, color: Colors.white),
              label: Text(tr('پاشەکەوت'), style: const TextStyle(color: Colors.white)),
            ),
    );
  }
}

class _TextFieldRow extends StatefulWidget {
  final String label;
  final String initial;
  final bool number;
  final ValueChanged<String> onChanged;
  const _TextFieldRow({required this.label, required this.initial, required this.onChanged, this.number = false});
  @override
  State<_TextFieldRow> createState() => _TextFieldRowState();
}

class _TextFieldRowState extends State<_TextFieldRow> {
  late final TextEditingController _c = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: TextField(
          controller: _c,
          keyboardType: widget.number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.multiline,
          maxLines: widget.number ? 1 : null,
          onChanged: widget.onChanged,
          decoration: InputDecoration(labelText: widget.label, border: const OutlineInputBorder(), isDense: true),
        ),
      );
}
