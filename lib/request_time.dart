// request_time.dart
// هەڵبژاردنی ڕۆژ و کاتژمێری داواکاری.
// یاسا: داواکاری لانیکەم یەک کاتژمێر دوای ئێستایە (بەڕێوەبەر کات پێویستە بۆ ناردنی ستاف و ١٥ خولەکی وەڵام).
// ڕۆژەکان تەنها ئەمڕۆ و ڕۆژانی داهاتوون (ڕۆژی ڕابردوو نییە).

import 'package:flutter/material.dart';
import 'ui_theme.dart';
import 'tr.dart';

const int kFirstRequestHour = 7;
const int kLastRequestHour = 23;
const int kRequestDays = 14;

DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

// یەکەمین کاتژمێری ڕێگەپێدراو بۆ ئەو ڕۆژە (null = ئەو ڕۆژە هیچ کاتێکی نەماوە)
int? earliestRequestHour(DateTime day, {DateTime? now}) {
  final n = now ?? DateTime.now();
  if (_dayOnly(day).isAfter(_dayOnly(n))) return kFirstRequestHour;
  if (_dayOnly(day).isBefore(_dayOnly(n))) return null;
  final soon = n.add(const Duration(hours: 1));
  if (soon.day != n.day) return null;
  // بۆ نموونە: ئێستا ١٠:٠٠ ← لە ١١:٠٠ەوە؛ ئێستا ١٠:٢٠ ← لە ١٢:٠٠ەوە
  var h = soon.hour + ((soon.minute > 0 || soon.second > 0) ? 1 : 0);
  if (h < kFirstRequestHour) h = kFirstRequestHour;
  return h > kLastRequestHour ? null : h;
}

// ڕۆژە هەڵبژێردراوەکان: ئەمڕۆ (ئەگەر کاتی ماوە) و ١٣ ڕۆژی داهاتوو
List<DateTime> requestDays({DateTime? now}) {
  final today = _dayOnly(now ?? DateTime.now());
  return [
    for (var i = 0; i < kRequestDays; i++) today.add(Duration(days: i)),
  ].where((d) => earliestRequestHour(d, now: now) != null).toList();
}

bool isValidRequestTime(DateTime? day, int? hour) {
  if (day == null || hour == null) return false;
  final e = earliestRequestHour(day);
  return e != null && hour >= e && hour <= kLastRequestHour;
}

String hourLabel(int h) => '${h.toString().padLeft(2, '0')}:00';

String _dayLabel(DateTime d) {
  final today = _dayOnly(DateTime.now());
  final diff = _dayOnly(d).difference(today).inDays;
  if (diff == 0) return tr('ئەمڕۆ');
  if (diff == 1) return tr('سبەی');
  return tr(const ['دووشەممە', 'سێشەممە', 'چوارشەممە', 'پێنجشەممە', 'هەینی', 'شەممە', 'یەکشەممە'][d.weekday - 1]);
}

// دوو ڕیز: ڕۆژەکان (ئاسۆیی) و کاتژمێرەکان. هەر گۆڕانێک onChanged دەبات.
class RequestTimePicker extends StatelessWidget {
  final DateTime? day;
  final int? hour;
  final void Function(DateTime day, int? hour) onChanged;
  const RequestTimePicker({super.key, required this.day, required this.hour, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final days = requestDays();
    final selDay = day == null ? null : _dayOnly(day!);
    final first = selDay == null ? null : earliestRequestHour(selDay);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [sIcon(Icons.calendar_month, VC.navy, 22), const SizedBox(width: 6), Text(tr('ڕۆژ'), style: const TextStyle(fontWeight: FontWeight.w800))]),
        const SizedBox(height: 8),
        SizedBox(
          height: 66,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: days.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final d = days[i];
              final on = selDay == d;
              return GestureDetector(
                onTap: () {
                  final e = earliestRequestHour(d)!;
                  onChanged(d, hour != null && hour! >= e ? hour : null);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 74,
                  decoration: BoxDecoration(
                    color: on ? VC.teal : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: on ? VC.teal : VC.line),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_dayLabel(d), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: on ? Colors.white : VC.slate)),
                      const SizedBox(height: 2),
                      Text('${d.day}/${d.month}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: on ? Colors.white : VC.ink)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [sIcon(Icons.schedule, VC.navy, 22), const SizedBox(width: 6), Text(tr('کاتژمێر'), style: const TextStyle(fontWeight: FontWeight.w800))]),
        const SizedBox(height: 8),
        if (selDay == null)
          Text(tr('سەرەتا ڕۆژێک هەڵبژێرە'), style: const TextStyle(color: VC.muted))
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var h = first!; h <= kLastRequestHour; h++)
                ChoiceChip(
                  label: Text(hourLabel(h), textDirection: TextDirection.ltr),
                  selected: hour == h,
                  showCheckmark: false,
                  selectedColor: VC.teal,
                  labelStyle: TextStyle(color: hour == h ? Colors.white : VC.ink, fontWeight: FontWeight.w700),
                  onSelected: (_) => onChanged(selDay, h),
                ),
            ],
          ),
        const SizedBox(height: 6),
        Text(tr('داواکاری لانیکەم یەک کاتژمێر دوای ئێستا دەبێت.'), style: const TextStyle(fontSize: 11.5, color: VC.muted)),
      ],
    );
  }
}

// پەنجەرەی هەڵبژاردنی کات (بۆ گۆڕینی کاتی داواکارییەکی پێشوو)
Future<(DateTime, int)?> pickRequestTime(BuildContext context, {DateTime? day, int? hour}) {
  DateTime? d = day != null && earliestRequestHour(day) != null ? DateTime(day.year, day.month, day.day) : null;
  int? h = isValidRequestTime(d, hour) ? hour : null;
  return showDialog<(DateTime, int)>(
    context: context,
    builder: (dc) => StatefulBuilder(
      builder: (context, setD) => AlertDialog(
        title: Text(tr('کاتی داواکراو')),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: RequestTimePicker(day: d, hour: h, onChanged: (nd, nh) => setD(() {
                  d = nd;
                  h = nh;
                })),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            onPressed: isValidRequestTime(d, h) ? () => Navigator.pop(dc, (d!, h!)) : null,
            child: Text(tr('پاشەکەوتکردن')),
          ),
        ],
      ),
    ),
  );
}
