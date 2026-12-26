import 'package:flutter/material.dart';
import 'tr.dart';

class ManagerAccountScreen extends StatefulWidget {
  const ManagerAccountScreen({super.key});

  @override
  State<ManagerAccountScreen> createState() => _ManagerAccountScreenState();
}

class _ManagerAccountScreenState extends State<ManagerAccountScreen> {
  // داتای حساباتی ستاف بەپێی ڕۆڵەکان (دینار)
  // پێشتر ژمارەی ساختە (30000، 67000...) تێدا بوو و وەک پارەی ڕاستەقینە پیشان دەدران،
  // و بە هەر کردنەوەیەک دەگەڕانەوە. ئێستا لە سفرەوە دەست پێدەکات و static ـە.
  static final Map<String, double> roleFinances = {
    'موقیم / Resident': 0.0,
    'دکتۆری پسپۆر / Specialist': 0.0,
    'پەرستار / Nurse': 0.0,
    'تاقیگە / Laboratory': 0.0,
  };

  // پێش سفرکردنەوە پرسیار دەکات (پێشتر بە یەک دەستلێدان بێ پرسیار سفر دەبووەوە)
  void _confirmReset(String key) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('سفرکردنەوەی هەژمار')),
        content: Text(tr('دڵنیای کە پارەی بەشی ({0}) وەرگیراوە و هەژمارەکەی سفر بکرێتەوە؟', [tr(key)])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C7A7B)),
            onPressed: () {
              Navigator.pop(dialogContext);
              setState(() => roleFinances[key] = 0.0);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(tr('پارەی بەشی ({0}) وەرگیرا و هەژمارەکەی سفر بووەوە ✓', [tr(key)]))),
              );
            },
            child: Text(tr('بەڵێ'), style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // ژماردنی کۆی گشتی پارەی هەموو بەشەکان
    double grandTotal = roleFinances.values.fold(0, (sum, val) => sum + val);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF2C7A7B),
        title: Text(tr('حساباتی ستاف و کۆی گشتی / Finance & Accounts')),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr('حساباتی وەگیراوی ستاف بەپێی بەشەکان:'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2C7A7B),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                children: roleFinances.entries.map((entry) {
                  return Card(
                    elevation: 2,
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: ListTile(
                      title: Text(
                        tr(entry.key),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(tr('پارەی کۆکراوەی ئەم مانگە لای ستاف')),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            tr('{0} دینار', [entry.value.toStringAsFixed(0)]),
                            style: const TextStyle(
                              color: Colors.green,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(width: 8),
                          // دوگمەی وەرگرتنی پارە و سفرکردنەوەی هەژماری کارمەند
                          IconButton(
                            icon: const Icon(Icons.check_circle_outline, color: Colors.teal),
                            tooltip: tr('وەرگرتنی پارە و سفرکردنەوەی هەژمار'),
                            onPressed: entry.value == 0 ? null : () => _confirmReset(entry.key),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const Divider(thickness: 2),
            const SizedBox(height: 8),
            // دوگمەی کۆی گشتی مانگانە
            ElevatedButton.icon(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: Text(tr('کۆی گشتی حساباتی مانگانە / Total Summary')),
                    content: Text(
                      tr('کۆی گشتی پارەی وەگیراوی سەرجەم بەشەکان لەم مانگەدا:\n\n💰 {0} دینار\n\n• موقیم: {1} دینار\n• دکتۆری پسپۆر: {2} دینار\n• پەرستار: {3} دینار\n• تاقیگە: {4} دینار\n\nتێبینی: ئەم ژمارانە دوای بەستنەوە بە سێرڤەر خۆکارانە پڕ دەبنەوە.', [grandTotal.toStringAsFixed(0), roleFinances['موقیم / Resident']?.toStringAsFixed(0), roleFinances['دکتۆری پسپۆر / Specialist']?.toStringAsFixed(0), roleFinances['پەرستار / Nurse']?.toStringAsFixed(0), roleFinances['تاقیگە / Laboratory']?.toStringAsFixed(0)]),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: Text(tr('باشە / OK')),
                      ),
                    ],
                  ),
                );
              },
              icon: const Icon(Icons.calculate, color: Colors.white),
              label: Text(
                tr('کۆی گشتی مانگانە / Total Summary'),
                style: TextStyle(fontSize: 16, color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}