import 'package:flutter/material.dart';
import 'main.dart'; // بۆ سیستمی زمانەکان
import 'app_store.dart';
import 'firebase_service.dart';
import 'catalog.dart';
import 'location_helper.dart';
import 'emergency_screens.dart';

// داواکاری خزمەتگوزاری: نەخۆش دەتوانێت چەند خزمەتگوزارییەک لە یەک داواکاریدا هەڵبژێرێت
// و ڕۆژ و کات (بە کاتژمێر، نەک خولەک) دیاری بکات. لیستەکە لەلایەن بەڕێوەبەرەوە دەگۆڕدرێت.
class TreatmentScreen extends StatefulWidget {
  final UserAccount account;

  const TreatmentScreen({super.key, required this.account});

  @override
  State<TreatmentScreen> createState() => _TreatmentScreenState();
}

class _TreatmentScreenState extends State<TreatmentScreen> {
  static const Color _teal = Color(0xFF2C7A7B);
  final Set<String> _selected = {};
  DateTime? _date;
  int? _hour;
  bool _busy = false;

  void _snack(String text, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 60)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  String _hourLabel(int h) => '${h.toString().padLeft(2, '0')}:00';

  Future<void> _send() async {
    final lang = AppLocalization.currentLang;
    final items = Catalog.active(Catalog.treatments).where((t) => _selected.contains(t.id)).toList();
    if (items.isEmpty) {
      _snack(AppLocalization.get('select_service_error'), Colors.orange);
      return;
    }
    if (_date == null || _hour == null) {
      _snack(AppLocalization.get('select_date_time_error'), Colors.orange);
      return;
    }

    setState(() => _busy = true);
    final position = await getCurrentPositionOrShowError(context);
    if (!mounted) return;
    setState(() => _busy = false);
    if (position == null) return;
    final gps = formatPosition(position);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalization.get('send_request_title'), style: const TextStyle(color: _teal, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final t in items) Text('• ${t.name(lang)}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Text('${AppLocalization.get('requested_time_label')}: ${AppStore.formatDay(_dateTs())} · ${_hourLabel(_hour!)}'),
            const SizedBox(height: 8),
            Text(AppLocalization.get('current_gps_label'), style: const TextStyle(fontSize: 13, color: Colors.grey)),
            Text(gps, textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.bold, color: _teal)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(AppLocalization.get('cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _teal),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(AppLocalization.get('final_send_btn'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      // فایلی سەردان خۆکارانە دروست دەبێت؛ ناوەکان بە کوردی بۆ بەڕێوەبەر و ستاف دەچن
      await FirebaseService.createCase(
        patient: widget.account,
        type: 'treatment',
        services: items.map((t) => t.nameKu).toList(),
        serviceIds: items.map((t) => t.id).toList(),
        location: '${widget.account.address}\nGPS: $gps',
        requestedDate: _date,
        requestedHour: _hour,
      );
      if (!mounted) return;
      setState(() {
        _selected.clear();
        _date = null;
        _hour = null;
      });
      _snack(AppLocalization.get('request_success_msg'), Colors.green);
    } catch (e) {
      if (mounted) _snack('${AppLocalization.get('generic_error')}\n$e', Colors.red);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  dynamic _dateTs() => _date == null ? null : AppStore.timestampOf(_date!);

  @override
  Widget build(BuildContext context) {
    final lang = AppLocalization.currentLang;
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: _teal,
        title: Text(AppLocalization.get('treatments_title')),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          ValueListenableBuilder<int>(
            valueListenable: Catalog.version,
            builder: (context, _, __) {
              final treatments = Catalog.active(Catalog.treatments);
              _selected.removeWhere((id) => !treatments.any((t) => t.id == id));
              if (treatments.isEmpty) {
                return Center(child: Text(AppLocalization.get('no_treatments')));
              }
              return ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  EmergencyBigButton(account: widget.account),
                  const SizedBox(height: 16),
                  Text(AppLocalization.get('choose_services_hint'), style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 8),
                  for (final t in treatments)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: CheckboxListTile(
                        activeColor: _teal,
                        value: _selected.contains(t.id),
                        title: Text(t.name(lang), style: const TextStyle(fontWeight: FontWeight.bold, color: _teal)),
                        subtitle: t.desc(lang).isEmpty ? null : Text(t.desc(lang)),
                        onChanged: (v) => setState(() => v == true ? _selected.add(t.id) : _selected.remove(t.id)),
                      ),
                    ),
                  const SizedBox(height: 10),
                  Text(AppLocalization.get('requested_time_label'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickDate,
                          icon: const Icon(Icons.calendar_today, color: _teal),
                          label: Text(_date == null ? AppLocalization.get('pick_day') : AppStore.formatDay(_dateTs())),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: _hour,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: AppLocalization.get('pick_hour'),
                            border: const OutlineInputBorder(),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          ),
                          items: [
                            for (var h = 7; h <= 23; h++) DropdownMenuItem(value: h, child: Text(_hourLabel(h))),
                          ],
                          onChanged: (v) => setState(() => _hour = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _teal,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _busy ? null : _send,
                      icon: const Icon(Icons.send, color: Colors.white),
                      label: Text(
                        '${AppLocalization.get('select_location_send_btn')}${_selected.isEmpty ? '' : ' (${_selected.length})'}',
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          if (_busy)
            Positioned.fill(
              child: Container(
                color: Colors.white.withValues(alpha: 0.8),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: _teal),
                      const SizedBox(height: 12),
                      Text(AppLocalization.get('locating_gps')),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
