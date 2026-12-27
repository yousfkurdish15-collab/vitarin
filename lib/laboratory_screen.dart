import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'main.dart';
import 'app_store.dart';
import 'firebase_service.dart';
import 'location_helper.dart';

class LaboratoryScreen extends StatefulWidget {
  final UserAccount account;

  const LaboratoryScreen({super.key, required this.account});

  @override
  State<LaboratoryScreen> createState() => _LaboratoryScreenState();
}

class _LaboratoryScreenState extends State<LaboratoryScreen> {
  bool _isBusy = false;
  final Set<String> _selectedTests = {};
  Map<String, String> _idsByName = {};

  // تەنها ناوی فەحسەکان دەخوێنرێتەوە؛ نرخەکان لە بەشێکی جیادان کە نەخۆش ناتوانێت بیخوێنێتەوە
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _testsStream = FirebaseService.streamLabTests();

  void _snack(String text, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
  }

  Future<void> _sendLabRequest() async {
    if (_selectedTests.isEmpty) {
      _snack(AppLocalization.get('select_test_error'), Colors.orange);
      return;
    }

    setState(() => _isBusy = true);
    final position = await getCurrentPositionOrShowError(context);
    if (!mounted) return;
    if (position == null) {
      setState(() => _isBusy = false);
      return;
    }

    try {
      // فایلی سەردان خۆکارانە دروست دەبێت
      await FirebaseService.createCase(
        patient: widget.account,
        type: 'lab',
        services: _selectedTests.toList(),
        labTestIds: _selectedTests.map((n) => _idsByName[n] ?? '').where((id) => id.isNotEmpty).toList(),
        location: '${widget.account.address}\nGPS: ${formatPosition(position)}',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      _snack('${AppLocalization.get('generic_error')}\n$e', Colors.red);
      return;
    }
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      _selectedTests.clear();
    });
    _showSuccessDialog();
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Text(
          AppLocalization.get('request_sent_success'),
          style: const TextStyle(color: Color(0xFF2C7A7B), fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("${AppLocalization.get('patient_name_label')}: ${widget.account.name}"),
            Text("${AppLocalization.get('phone_label')}: ${widget.account.phone}"),
            Text("${AppLocalization.get('age_label')}: ${widget.account.age}"),
            const SizedBox(height: 10),
            Text(
              AppLocalization.get('lab_request_sent_desc'),
              style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C7A7B)),
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppLocalization.get('ok_btn'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2C7A7B),
        title: Text(AppLocalization.get('laboratory_title')),
        centerTitle: true,
      ),
      // لیستەکە هەمیشە دەمێنێتەوە و بارکردن لەسەری پیشان دەدرێت
      // (stream ـی Firestore نابێت دوو جار گوێی لێ بگیرێت)
      body: Stack(
        children: [
          Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  color: const Color(0xFFE6FFFA),
                  child: Text(
                    "${AppLocalization.get('patient_name_label')}: ${widget.account.name} | ${AppLocalization.get('age_label')}: ${widget.account.age}",
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2C7A7B)),
                  ),
                ),
                Expanded(
                  child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _testsStream,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(child: Text('${AppLocalization.get('generic_error')}\n${snapshot.error}', textAlign: TextAlign.center));
                      }
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator(color: Color(0xFF2C7A7B)));
                      }
                      _idsByName = {
                        for (final d in snapshot.data!.docs)
                          if (d.data()['archived'] != true) (d.data()['name'] ?? '').toString(): d.id,
                      };
                      final tests = _idsByName.keys.where((n) => n.isNotEmpty).toList();
                      // ئەگەر بەڕێوەبەر فەحسێکی سڕییەوە، لە هەڵبژاردنەکانیش لادەبرێت
                      _selectedTests.removeWhere((t) => !tests.contains(t));

                      if (tests.isEmpty) {
                        return Center(
                          child: Text(AppLocalization.get('no_tests'), style: const TextStyle(color: Colors.grey, fontSize: 16)),
                        );
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.all(15),
                        itemCount: tests.length,
                        itemBuilder: (context, index) {
                          final name = tests[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            child: CheckboxListTile(
                              activeColor: const Color(0xFF2C7A7B),
                              title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                              value: _selectedTests.contains(name),
                              onChanged: (value) {
                                setState(() {
                                  if (value == true) {
                                    _selectedTests.add(name);
                                  } else {
                                    _selectedTests.remove(name);
                                  }
                                });
                              },
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2C7A7B),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: _sendLabRequest,
                      child: Text(
                        AppLocalization.get('send_request_btn'),
                        style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          if (_isBusy)
            Positioned.fill(
              child: Container(
                color: Colors.white.withValues(alpha: 0.85),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: Color(0xFF2C7A7B)),
                      const SizedBox(height: 15),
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
