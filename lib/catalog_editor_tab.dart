// catalog_editor_tab.dart
// تابی «لیستەکان» لای بەڕێوەبەر: زیادکردن، دەستکاری، شاردنەوە و ڕیزکردنی خاڵەکانی
// چارەسەر، نەخۆشی درێژخایەن، بەدواداچوون و ڕۆڵی ستاف.

import 'dart:async';
import 'package:flutter/material.dart';
import 'catalog.dart';
import 'app_store.dart';
import 'firebase_service.dart';
import 'confirm_delete.dart';

const Color _teal = Color(0xFF2C7A7B);

class CatalogEditorTab extends StatefulWidget {
  const CatalogEditorTab({super.key});

  @override
  State<CatalogEditorTab> createState() => _CatalogEditorTabState();
}

class _CatalogEditorTabState extends State<CatalogEditorTab> {
  String _list = Catalog.treatments;
  // نرخی بنەڕەتی (تەنها بەڕێوەبەر و ستاف دەیبینن)
  StreamSubscription<dynamic>? _pricesSub;
  Map<String, num> _prices = {};

  @override
  void initState() {
    super.initState();
    _pricesSub = FirebaseService.streamServicePrices().listen((q) {
      if (!mounted) return;
      setState(() => _prices = {for (final d in q.docs) d.id: (d.data()['price'] as num?) ?? 0});
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _pricesSub?.cancel();
    super.dispose();
  }
  // تەنها کردارەکانی پەرستار نرخیان هەیە؛ خزمەتگوزارییەکان تەنها داواکارین
  bool _hasPrice(String list) => list == Catalog.procedures;

  Future<void> _run(Future<void> Function() action, {String? success}) async {
    try {
      await action();
      if (success != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(success)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('هەڵە: $e'), backgroundColor: Colors.red));
      }
    }
  }

  void _editDialog({CatalogItem? existing}) {
    final ku = TextEditingController(text: existing?.nameKu ?? '');
    final ar = TextEditingController(text: existing?.nameAr ?? '');
    final en = TextEditingController(text: existing?.nameEn ?? '');
    final dKu = TextEditingController(text: existing?.descKu ?? '');
    final dAr = TextEditingController(text: existing?.descAr ?? '');
    final dEn = TextEditingController(text: existing?.descEn ?? '');
    bool needsDays = existing?.needsDays ?? false;
    bool needsDoctor = existing?.needsDoctor ?? false;
    final list = existing?.list ?? _list;
    final withDesc = list == Catalog.treatments;
    final withFlags = list == Catalog.followUps;
    final withPrice = _hasPrice(list);
    final priceC = TextEditingController(
        text: existing != null && (_prices[existing.id] ?? 0) > 0 ? _prices[existing.id]!.toStringAsFixed(0) : '');

    Widget field(TextEditingController c, String label, {TextDirection? dir}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextField(
            controller: c,
            textDirection: dir,
            decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          ),
        );

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'خاڵی نوێ: ${Catalog.listTitles[list]}' : 'دەستکاری خاڵ'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  field(ku, 'ناو بە کوردی (پێویستە)'),
                  field(ar, 'ناو بە عەرەبی (ئارەزوومەندانە)'),
                  field(en, 'ناو بە ئینگلیزی (ئارەزوومەندانە)', dir: TextDirection.ltr),
                  if (withDesc) ...[
                    field(dKu, 'وەسف بە کوردی'),
                    field(dAr, 'وەسف بە عەرەبی'),
                    field(dEn, 'وەسف بە ئینگلیزی', dir: TextDirection.ltr),
                  ],
                  if (withPrice)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: TextField(
                        controller: priceC,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'نرخی بنەڕەتی (دینار) — نەخۆش نایبینێت',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  if (withFlags) ...[
                    CheckboxListTile(
                      value: needsDays,
                      activeColor: _teal,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('ستاف ژمارەی ڕۆژ بنووسێت'),
                      onChanged: (v) => setDialogState(() => needsDays = v ?? false),
                    ),
                    CheckboxListTile(
                      value: needsDoctor,
                      activeColor: _teal,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('ستاف ناوی دکتۆر بنووسێت'),
                      onChanged: (v) => setDialogState(() => needsDoctor = v ?? false),
                    ),
                  ],
                  const Text(
                    'ئەگەر وەرگێڕان نەنووسرا، ناوی کوردی بۆ هەموو زمانەکان پیشان دەدرێت.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('پاشگەزبوونەوە')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _teal),
              onPressed: () {
                final nameKu = ku.text.trim();
                if (nameKu.isEmpty) return;
                final item = CatalogItem(
                  id: existing?.id ?? '',
                  list: list,
                  nameKu: nameKu,
                  nameAr: ar.text.trim(),
                  nameEn: en.text.trim(),
                  descKu: dKu.text.trim(),
                  descAr: dAr.text.trim(),
                  descEn: dEn.text.trim(),
                  active: existing?.active ?? true,
                  needsDays: withFlags && needsDays,
                  needsDoctor: withFlags && needsDoctor,
                  order: existing?.order ?? 0,
                );
                Navigator.pop(dialogContext);
                final price = num.tryParse(AppStore.normalizeDigits(priceC.text.trim()));
                _run(
                  () async {
                    String id = item.id;
                    if (existing == null) {
                      id = await Catalog.add(item);
                    } else {
                      await Catalog.update(item);
                    }
                    if (withPrice && price != null && id.isNotEmpty) await FirebaseService.setServicePrice(id, price);
                  },
                  success: existing == null ? 'خاڵەکە زیاد کرا ✓' : 'خاڵەکە گۆڕدرا ✓',
                );
              },
              child: const Text('پاشەکەوتکردن', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Catalog.version,
      builder: (context, _, __) {
        final items = Catalog.all(_list);
        return Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Row(
                children: [
                  for (final entry in Catalog.listTitles.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(entry.value),
                        selected: _list == entry.key,
                        selectedColor: _teal.withValues(alpha: 0.2),
                        onSelected: (_) => setState(() => _list = entry.key),
                      ),
                    ),
                ],
              ),
            ),
            if (!Catalog.isSeeded(_list))
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Text(
                  'ئەمانە خاڵە بنەڕەتییەکانن. لە یەکەم گۆڕانکاریدا خۆکارانە پاشەکەوت دەکرێن.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: ElevatedButton.icon(
                onPressed: () => _editDialog(),
                icon: const Icon(Icons.add, color: Colors.white),
                label: Text('زیادکردنی خاڵ بۆ ${Catalog.listTitles[_list]}', style: const TextStyle(color: Colors.white)),
                style: ElevatedButton.styleFrom(backgroundColor: _teal, minimumSize: const Size(double.infinity, 46)),
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? const Center(child: Text('هیچ خاڵێک نییە', style: TextStyle(color: Colors.grey)))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final extras = <String>[
                          if (item.nameAr.isNotEmpty) item.nameAr,
                          if (item.nameEn.isNotEmpty) item.nameEn,
                          if (item.needsDays) 'ژمارەی ڕۆژ',
                          if (item.needsDoctor) 'ناوی دکتۆر',
                          if (_hasPrice(item.list) && (_prices[item.id] ?? 0) > 0) '💰 ${_prices[item.id]!.toStringAsFixed(0)} دینار',
                        ];
                        return Card(
                          color: item.active ? null : Colors.grey.shade200,
                          child: ListTile(
                            title: Text(
                              item.nameKu,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                decoration: item.active ? null : TextDecoration.lineThrough,
                                color: item.active ? null : Colors.grey,
                              ),
                            ),
                            subtitle: Text(item.active ? extras.join(' · ') : 'شاردراوە — فایلە کۆنەکان ناوەکەیان دەمێنێت'),
                            onTap: () => _editDialog(existing: item),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.arrow_upward, size: 20),
                                  onPressed: index == 0 ? null : () => _run(() => Catalog.move(item, -1)),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.arrow_downward, size: 20),
                                  onPressed: index == items.length - 1 ? null : () => _run(() => Catalog.move(item, 1)),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_forever, color: Colors.red),
                                  tooltip: 'سڕینەوەی تەواو',
                                  onPressed: () async {
                                    final ok = await confirmDelete(context,
                                        title: 'سڕینەوەی «${item.nameKu}»',
                                        body: 'ئەم خاڵە بە تەواوی لە لیستەکە دەسڕدرێتەوە. (بۆ هێشتنەوەی ناوی لە فایلە کۆنەکان، دەتوانیت لە جیاتی ئەوە بیشاریتەوە.)');
                                    if (ok) _run(() => Catalog.delete(item), success: 'خاڵەکە سڕایەوە');
                                  },
                                ),
                                IconButton(
                                  icon: Icon(item.active ? Icons.visibility_off : Icons.visibility,
                                      color: item.active ? Colors.red : Colors.green),
                                  tooltip: item.active ? 'لابردن (شاردنەوە)' : 'گەڕاندنەوە',
                                  onPressed: () => _run(
                                    () => Catalog.setActive(item, !item.active),
                                    success: item.active ? 'خاڵەکە لابرا' : 'خاڵەکە گەڕێنرایەوە',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
