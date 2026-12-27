import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'main.dart';
import 'app_store.dart';
import 'firebase_service.dart';
import 'tr.dart';
import 'patient_private_screens.dart';

// جۆری فایل کە نەخۆش خۆی دایدەنێت
Map<String, String> get fileKinds => {
      'prescription': tr('ڕەچەتەی پزیشک'),
      'result': tr('ئەنجامی فەحس'),
      'note': tr('تێبینی / زانیاری'),
    };
IconData fileKindIcon(String k) => k == 'prescription' ? Icons.receipt_long : (k == 'result' ? Icons.biotech : Icons.sticky_note_2);

class FileScreen extends StatefulWidget {
  final UserAccount account;

  const FileScreen({super.key, required this.account});

  @override
  State<FileScreen> createState() => _FileScreenState();
}

class _FileScreenState extends State<FileScreen> {
  bool _isAuthenticated = false;
  // stream لە کاتی کردنەوەی فایلەکاندا دروست دەکرێت، نەک لە هەر build ـێکدا
  Stream<QuerySnapshot<Map<String, dynamic>>>? _filesStream;

  void _snack(String text, {Color color = Colors.red}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
  }

  // پاسۆرد لە Firebase دەپشکنرێت (هەمان پاسۆردی ئەکاونت)
  @override
  void initState() {
    super.initState();
    // لە پرۆفایلەوە دەکرێتەوە: یەکسەر پاسۆرد دەپرسێت
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_isAuthenticated) _showPasswordDialog();
    });
  }

  void _showPasswordDialog() {
    final controller = TextEditingController();
    bool checking = false;
    String? error;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> check() async {
            if (controller.text.isEmpty) return;
            setDialogState(() {
              checking = true;
              error = null;
            });
            final result = await FirebaseService.reauthenticate(controller.text);
            if (!dialogContext.mounted) return;
            if (result == null) {
              Navigator.pop(dialogContext);
              if (mounted) {
                setState(() {
                  _filesStream = FirebaseService.streamFilesOf(widget.account.uid);
                  _isAuthenticated = true;
                });
              }
            } else {
              setDialogState(() {
                checking = false;
                error = AppLocalization.get(result);
              });
            }
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            title: Text(AppLocalization.get('password_request_title')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(AppLocalization.get('files_password_hint'), style: const TextStyle(fontSize: 13, color: Colors.grey)),
                const SizedBox(height: 15),
                TextField(
                  controller: controller,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: AppLocalization.get('password_label'),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF2C7A7B)),
                  ),
                  onSubmitted: (_) => checking ? null : check(),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!, style: const TextStyle(color: Colors.red)),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: checking ? null : () => Navigator.pop(dialogContext),
                child: Text(AppLocalization.get('cancel'), style: const TextStyle(color: Colors.grey)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C7A7B)),
                onPressed: checking ? null : check,
                child: checking
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text(AppLocalization.get('login_btn'), style: const TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  void _addNewFileDialog() {
    final noteController = TextEditingController();
    Uint8List? imageBytes;
    bool saving = false;
    String kind = 'prescription';
    final picker = ImagePicker();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            Future<void> save() async {
              final note = noteController.text.trim();
              // فایلی بەتاڵ (بێ تێبینی و بێ وێنە) پاشەکەوت ناکرێت
              if (note.isEmpty && imageBytes == null) {
                Navigator.pop(dialogContext);
                return;
              }
              setStateDialog(() => saving = true);
              try {
                await FirebaseService.addFile(widget.account, note, imageBytes, kind: kind);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              } catch (e) {
                setStateDialog(() => saving = false);
                if (mounted) _snack('${AppLocalization.get('generic_error')}\n$e');
              }
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              title: Text(tr('زیادکردنی ڕەچەتە، فەحس یان تێبینی')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final e in fileKinds.entries)
                          ChoiceChip(
                            avatar: Icon(fileKindIcon(e.key), size: 18),
                            label: Text(e.value),
                            selected: kind == e.key,
                            selectedColor: const Color(0xFFB2F5EA),
                            onSelected: saving ? null : (_) => setStateDialog(() => kind = e.key),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: noteController,
                      maxLines: 6,
                      minLines: 4,
                      decoration: InputDecoration(
                        labelText: AppLocalization.get('write_note_hint'),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 15),
                    imageBytes != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(imageBytes!, height: 150, width: 150, fit: BoxFit.cover),
                          )
                        : Text(AppLocalization.get('no_image_selected')),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final source in [ImageSource.camera, ImageSource.gallery])
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C7A7B)),
                            onPressed: saving
                                ? null
                                : () async {
                                    // قەبارە بچووک دەکرێتەوە بۆ سنووری ١ مێگابایتی Firestore
                                    final XFile? image = await picker.pickImage(
                                      source: source,
                                      imageQuality: 60,
                                      maxWidth: 1280,
                                      maxHeight: 1280,
                                    );
                                    if (image == null || !context.mounted) return;
                                    final bytes = await image.readAsBytes();
                                    if (!context.mounted) return;
                                    if (bytes.length > 900 * 1024) {
                                      _snack(AppLocalization.get('image_too_big'));
                                      return;
                                    }
                                    setStateDialog(() => imageBytes = bytes);
                                  },
                            icon: Icon(source == ImageSource.camera ? Icons.camera_alt : Icons.photo_library, color: Colors.white),
                            label: Text(
                              AppLocalization.get(source == ImageSource.camera ? 'take_photo_camera' : 'pick_gallery'),
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(dialogContext),
                  child: Text(AppLocalization.get('cancel'), style: const TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2C7A7B)),
                  onPressed: saving ? null : save,
                  child: saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : Text(AppLocalization.get('save'), style: const TextStyle(color: Colors.white)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // فایلەکان تا ٣ ساڵ ناسڕێنەوە؛ نەخۆش تەنها لە لیستی خۆی لایدەبات و لای بەڕێوەبەر دەمێنێتەوە
  void _hideFile(String id) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalization.get('hide_file_title')),
        content: Text(AppLocalization.get('hide_file_desc')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppLocalization.get('cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(dialogContext);
              try {
                await FirebaseService.hideFile(id);
              } catch (e) {
                if (mounted) _snack('${AppLocalization.get('generic_error')}\n$e');
              }
            },
            child: Text(AppLocalization.get('hide_file_btn'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appBar = AppBar(
      backgroundColor: const Color(0xFF2C7A7B),
      title: Text(tr('ڕەچەتە و فەحسەکانی خۆم')),
      centerTitle: true,
      actions: _isAuthenticated
          ? [
              IconButton(icon: const Icon(Icons.add, size: 30), onPressed: _addNewFileDialog),
              IconButton(
                icon: const Icon(Icons.lock_outline),
                onPressed: () => setState(() => _isAuthenticated = false),
              ),
            ]
          : null,
    );

    if (!_isAuthenticated) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: appBar,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_rounded, size: 70, color: Color(0xFF2C7A7B)),
                const SizedBox(height: 20),
                Text(
                  AppLocalization.get('enter_password_prompt'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2C7A7B),
                    minimumSize: const Size(200, 45),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _showPasswordDialog,
                  child: Text(AppLocalization.get('open_password_dialog'),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: appBar,
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _filesStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('${AppLocalization.get('generic_error')}\n${snapshot.error}', textAlign: TextAlign.center));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF2C7A7B)));
          }
          // نوێترین لە سەرەوە (ڕیزکردن لێرە دەکرێت بۆ ئەوەی index ـی تایبەت لە Firestore پێویست نەبێت)
          final docs = snapshot.data!.docs.where((d) => d.data()['hiddenByPatient'] != true).toList()
            ..sort((a, b) {
              final ta = a.data()['createdAt'];
              final tb = b.data()['createdAt'];
              if (ta is! Timestamp) return -1;
              if (tb is! Timestamp) return 1;
              return tb.compareTo(ta);
            });

          return ListView.builder(
            itemCount: docs.length + 2,
            itemBuilder: (context, i) {
              if (i == 0) return ActiveCareFilesSection(account: widget.account);
              if (i == 1) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: docs.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 30),
                          child: Text(tr('هێشتا هیچت دانەناوە. بە دوگمەی + لە سەرەوە وێنەی ڕەچەتە یان ئەنجامی فەحس زیاد بکە.'),
                              textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 15)),
                        )
                      : Text(tr('ئەوەی خۆت داتناوە'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF2C7A7B))),
                );
              }
              final index = i - 2;
              final data = docs[index].data();
              final kind = (data['kind'] ?? 'note').toString();
              final image = data['image'];
              final Uint8List? imageBytes = image is Blob ? image.bytes : null;
              final String note = (data['note'] ?? '').toString();
              return Card(
                margin: const EdgeInsets.all(10),
                elevation: 3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Icon(fileKindIcon(kind), color: const Color(0xFF2C7A7B)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              "${fileKinds[kind] ?? fileKinds['note']} · ${AppStore.formatTimestamp(data['createdAt'])}",
                              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[700], fontSize: 13),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _hideFile(docs[index].id),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(note.isEmpty ? AppLocalization.get('no_note_written') : note, style: const TextStyle(fontSize: 16)),
                      if (imageBytes != null) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(imageBytes, height: 200, width: double.infinity, fit: BoxFit.cover),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
