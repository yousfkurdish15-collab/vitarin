// contact_screens.dart
// نەخۆش ← بەڕێوەبەر: ڕەخنە و گلەیی، و چاتی ڕاستەوخۆ. هەمان شاشەی چات بۆ بەڕێوەبەریش بەکاردێت.
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'app_store.dart';
import 'contact_service.dart';
import 'firebase_service.dart';
import 'media_widgets.dart';
import 'tr.dart';
import 'manager_delete.dart';

const _teal = Color(0xFF2C7A7B);

int _ms(dynamic t) => t is Timestamp ? t.millisecondsSinceEpoch : DateTime.now().millisecondsSinceEpoch;

// ================================================================ نەخۆش: هەڵبژاردنی جۆری پەیوەندی
class ContactManagerScreen extends StatelessWidget {
  final UserAccount account;
  const ContactManagerScreen({super.key, required this.account});

  Widget _option(BuildContext context, IconData icon, Color color, String title, String sub, String type) => Card(
        margin: const EdgeInsets.only(bottom: 14),
        child: ListTile(
          contentPadding: const EdgeInsets.all(14),
          leading: CircleAvatar(radius: 26, backgroundColor: color.withValues(alpha: 0.15), child: Icon(icon, color: color, size: 28)),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          subtitle: Text(sub),
          trailing: const Icon(Icons.arrow_forward_ios, size: 16),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PatientConversationsScreen(account: account, type: type))),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(backgroundColor: _teal, title: Text(tr('پەیوەندی بە بەڕێوەبەر')), centerTitle: true),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _option(context, Icons.rate_review, Colors.orange, tr('ڕەخنە و گلەیی'),
            tr('ڕەخنەکەت بنووسە؛ بەڕێوەبەر دەیبینێت و وەڵامت دەداتەوە.'), ContactService.typeComplaint),
        _option(context, Icons.chat, _teal, tr('قسەکردن لەگەڵ بەڕێوەبەر'),
            tr('چاتی ڕاستەوخۆ: بەڕێوەبەر یەکسەر ئاگادار دەکرێتەوە.'), ContactService.typeChat),
      ]),
    );
  }
}

// ================================================================ نەخۆش: لیستی ڕەخنە یان چاتەکانی خۆی
class PatientConversationsScreen extends StatefulWidget {
  final UserAccount account;
  final String type;
  const PatientConversationsScreen({super.key, required this.account, required this.type});

  @override
  State<PatientConversationsScreen> createState() => _PatientConversationsScreenState();
}

class _PatientConversationsScreenState extends State<PatientConversationsScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = ContactService.streamPatientConversations(widget.account.uid);
  bool get _isChat => widget.type == ContactService.typeChat;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(backgroundColor: _teal, title: Text(_isChat ? tr('قسەکردن لەگەڵ بەڕێوەبەر') : tr('ڕەخنە و گلەیی')), centerTitle: true),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
          final docs = snap.data!.docs.where((d) => d.data()['type'] == widget.type).toList()
            ..sort((a, b) => _ms(b.data()['lastAt']).compareTo(_ms(a.data()['lastAt'])));
          final hasOpen = docs.any((d) => d.data()['status'] == 'open');
          return ListView(padding: const EdgeInsets.all(12), children: [
            if (!_isChat || !hasOpen)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: _isChat ? _teal : Colors.orange, minimumSize: const Size.fromHeight(50)),
                  icon: Icon(_isChat ? Icons.chat : Icons.edit, color: Colors.white),
                  label: Text(_isChat ? tr('دەستپێکردنی چات') : tr('نووسینی ڕەخنەی نوێ'), style: const TextStyle(color: Colors.white, fontSize: 16)),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ConversationScreen(account: widget.account, type: widget.type, manager: false)),
                  ),
                ),
              ),
            if (docs.isEmpty)
              Padding(padding: const EdgeInsets.all(30), child: Center(child: Text(tr('هێشتا هیچ نامەیەک نییە'), style: const TextStyle(color: Colors.grey)))),
            for (final d in docs) _ConvTile(id: d.id, data: d.data(), account: widget.account, manager: false),
          ]);
        },
      ),
    );
  }
}

class _ConvTile extends StatelessWidget {
  final String id;
  final Map<String, dynamic> data;
  final UserAccount? account;
  final bool manager;
  const _ConvTile({required this.id, required this.data, this.account, required this.manager});

  @override
  Widget build(BuildContext context) {
    final open = data['status'] == 'open';
    final unread = manager ? data['unreadManager'] == true : data['unreadPatient'] == true;
    return Card(
      child: ListTile(
        leading: Icon(data['type'] == ContactService.typeChat ? Icons.chat : Icons.rate_review, color: open ? _teal : Colors.grey),
        title: Text(manager ? '${data['patientName'] ?? ''} · ${data['patientPhone'] ?? ''}' : (data['lastText'] ?? '').toString(),
            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: unread ? FontWeight.bold : FontWeight.normal)),
        subtitle: Text(
          '${manager ? '${data['lastText'] ?? ''}\n' : ''}${AppStore.formatTimestamp(data['lastAt'])} · ${open ? tr('کراوە') : tr('داخراوە')}',
          maxLines: 2,
        ),
        isThreeLine: manager,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (unread) const Badge(label: Text('!'), backgroundColor: Colors.red),
          if (manager && ManagerSession.canDelete)
            IconButton(
              icon: const Icon(Icons.delete_forever, color: Colors.red),
              tooltip: tr('سڕینەوە'),
              onPressed: () async {
                final name = (data['patientName'] ?? '').toString();
                if (!await confirmManagerDelete(context, tr('گفتوگۆی {0} لەگەڵ هەموو نامەکانی دەسڕدرێتەوە.', [name]))) return;
                try {
                  await ContactService.deleteConversation(id, name);
                } catch (e) {
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red));
                }
              },
            ),
        ]),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ConversationScreen(account: account, type: (data['type'] ?? '').toString(), convId: id, manager: manager)),
        ),
      ),
    );
  }
}

// ================================================================ شاشەی نامەکان (نەخۆش یان بەڕێوەبەر)
class ConversationScreen extends StatefulWidget {
  final UserAccount? account; // نەخۆش
  final String type;
  final String? convId; // null = نوێ
  final bool manager;
  const ConversationScreen({super.key, this.account, required this.type, this.convId, required this.manager});

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  String? _id;
  final _text = TextEditingController();
  Uint8List? _image;
  VoiceClip? _voice;
  bool _sending = false;

  bool get _isChat => widget.type == ContactService.typeChat;

  @override
  void initState() {
    super.initState();
    _id = widget.convId;
    if (_id != null) ContactService.markRead(_id!, byManager: widget.manager);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _snack(String t, Color c) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), backgroundColor: c));

  Future<void> _send(Map<String, dynamic>? conv) async {
    final text = _text.text.trim();
    if (text.isEmpty && _image == null && _voice == null) return;
    setState(() => _sending = true);
    try {
      if (_id == null) {
        _id = await ContactService.startConversation(widget.account!, widget.type,
            text: text, image: _image, audio: _voice?.bytes, audioMime: _voice?.mime ?? '');
      } else {
        await ContactService.sendMessage(_id!, conv ?? const {},
            fromManager: widget.manager, text: text, image: _image, audio: _voice?.bytes, audioMime: _voice?.mime ?? '');
      }
      _text.clear();
      setState(() {
        _image = null;
        _voice = null;
      });
      if (!_isChat && !widget.manager && mounted) _snack(tr('ڕەخنەکەت نێردرا ✓ کاتێک بەڕێوەبەر وەڵامی دایەوە، لێرە دەیبینیت.'), Colors.green);
    } catch (e) {
      if (mounted) _snack(tr('هەڵە: {0}', [e]), Colors.red);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _close(Map<String, dynamic> conv) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(_isChat ? tr('داخستنی چات') : tr('داخستنی ڕەخنە')),
        content: Text(tr('دوای داخستن، نەخۆش ناتوانێت نامەی تر لێرە بنێرێت.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('داخستن'))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ContactService.closeConversation(_id!, conv);
    } catch (e) {
      if (mounted) _snack(tr('هەڵە: {0}', [e]), Colors.red);
    }
  }

  Future<void> _editMessage(String id, String current) async {
    final c = TextEditingController(text: current);
    final text = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tr('ڕاستکردنەوەی نامە')),
        content: TextField(controller: c, autofocus: true, minLines: 1, maxLines: 6, decoration: const InputDecoration(border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: Text(tr('پاشەکەوتکردن'))),
        ],
      ),
    );
    if (text == null || text.isEmpty || text == current.trim()) return;
    try {
      await ContactService.editMessage(_id!, id, text);
    } catch (e) {
      if (mounted) _snack(tr('هەڵە: {0}', [e]), Colors.red);
    }
  }

  Future<void> _deleteMessage(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(tr('سڕینەوەی نامە')),
        content: Text(tr('ئەم نامەیە لای هەردووکتان دەسڕدرێتەوە.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('پاشگەزبوونەوە'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(d, true),
            child: Text(tr('سڕینەوە'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ContactService.deleteMessage(_id!, id);
    } catch (e) {
      if (mounted) _snack(tr('هەڵە: {0}', [e]), Colors.red);
    }
  }

  Widget _bubble(String id, Map<String, dynamic> m, {required bool open}) {
    // ڕاستکردنەوە: تەنها نووسەری نامەکە. سڕینەوە: نووسەر یان بەڕێوەبەر. نەخۆش تەنها تا گفتوگۆکە کراوەیە.
    final own = m['senderUid'] == FirebaseService.currentUid;
    final text = (m['text'] ?? '').toString();
    final canEdit = own && text.isNotEmpty && (widget.manager || open);
    final canDelete = widget.manager || (own && open);
    final mine = (m['fromManager'] == true) == widget.manager;
    final img = m['image'] is Blob ? (m['image'] as Blob).bytes : null;
    final audio = m['audio'] is Blob ? (m['audio'] as Blob).bytes : null;
    final color = mine ? _teal : Colors.white;
    final fg = mine ? Colors.white : Colors.black87;
    return Align(
      alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14), boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 2)]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!mine) Text(m['fromManager'] == true ? tr('بەڕێوەبەر') : tr('نەخۆش'), style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold)),
          if (img != null)
            GestureDetector(
              onTap: () => showImageFull(context, img),
              child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(img, width: 220, fit: BoxFit.cover)),
            ),
          if (audio != null) VoicePlayer(bytes: audio, mime: (m['audioMime'] ?? 'audio/webm').toString(), color: mine ? Colors.white : _teal),
          if (text.isNotEmpty) Text(text, style: TextStyle(color: fg, fontSize: 15)),
          const SizedBox(height: 2),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(
              child: Text('${AppStore.formatTimestamp(m['createdAt'])}${m['editedAt'] != null ? ' · ${tr('ڕاستکراوەتەوە')}' : ''}',
                  style: TextStyle(fontSize: 10, color: mine ? Colors.white70 : Colors.grey)),
            ),
            if (canEdit || canDelete)
              PopupMenuButton<String>(
                tooltip: tr('هەڵبژاردەکان'),
                padding: EdgeInsets.zero,
                icon: Icon(Icons.more_vert, size: 18, color: mine ? Colors.white : Colors.grey),
                onSelected: (v) => v == 'edit' ? _editMessage(id, text) : _deleteMessage(id),
                itemBuilder: (_) => [
                  if (canEdit) PopupMenuItem(value: 'edit', child: Row(children: [const Icon(Icons.edit, color: _teal), const SizedBox(width: 8), Text(tr('ڕاستکردنەوە'))])),
                  if (canDelete) PopupMenuItem(value: 'delete', child: Row(children: [const Icon(Icons.delete, color: Colors.red), const SizedBox(width: 8), Text(tr('سڕینەوە'))])),
                ],
              ),
          ]),
        ]),
      ),
    );
  }

  Widget _composer(Map<String, dynamic>? conv) {
    return SafeArea(
      top: false,
      child: Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (_image != null || _voice != null)
            Row(children: [
              if (_image != null) ...[
                ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(_image!, width: 50, height: 50, fit: BoxFit.cover)),
                IconButton(icon: const Icon(Icons.close, color: Colors.red), onPressed: () => setState(() => _image = null)),
              ],
              if (_voice != null) ...[
                VoicePlayer(bytes: _voice!.bytes, mime: _voice!.mime),
                Text('${_voice!.seconds}s'),
                IconButton(icon: const Icon(Icons.close, color: Colors.red), onPressed: () => setState(() => _voice = null)),
              ],
            ]),
          Row(children: [
            IconButton(
              tooltip: tr('وێنە'),
              icon: const Icon(Icons.photo, color: _teal),
              onPressed: () async {
                final b = await pickSmallImage(context);
                if (b != null) setState(() => _image = b);
              },
            ),
            IconButton(
              tooltip: tr('کامێرا'),
              icon: const Icon(Icons.photo_camera, color: _teal),
              onPressed: () async {
                final b = await pickSmallImage(context, source: ImageSource.camera);
                if (b != null) setState(() => _image = b);
              },
            ),
            VoiceRecordButton(onRecorded: (v) => setState(() => _voice = v)),
            Expanded(
              child: TextField(
                controller: _text,
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: !_isChat && !widget.manager ? tr('ڕەخنە یان گلەییەکەت بنووسە...') : tr('نامە بنووسە...'),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            _sending
                ? const Padding(padding: EdgeInsets.all(10), child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)))
                : IconButton(icon: const Icon(Icons.send, color: _teal), onPressed: () => _send(conv)),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = _isChat ? tr('قسەکردن لەگەڵ بەڕێوەبەر') : tr('ڕەخنە و گلەیی');
    if (_id == null) {
      return Scaffold(
        backgroundColor: const Color(0xFFF1F5F5),
        appBar: AppBar(backgroundColor: _teal, title: Text(title), centerTitle: true),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(_isChat ? tr('نامەکەت بنووسە؛ بەڕێوەبەر یەکسەر ئاگادار دەکرێتەوە.') : tr('ڕەخنە یان گلەییەکەت بنووسە. دەتوانیت وێنە یان دەنگیش دابنێیت.'),
                textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 15)),
          ),
        ),
        bottomNavigationBar: _composer(null),
      );
    }
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ContactService.streamConversation(_id!),
      builder: (context, cs) {
        final conv = cs.data?.data();
        final open = conv?['status'] == 'open';
        // ڕەخنە: نەخۆش تەنها یەک جار دەنووسێت، دواتر چاوەڕێی وەڵام دەکات
        final canWrite = open && (widget.manager || _isChat);
        return Scaffold(
          backgroundColor: const Color(0xFFF1F5F5),
          appBar: AppBar(
            backgroundColor: _teal,
            title: Text(widget.manager && conv != null ? '${conv['patientName'] ?? ''}' : title),
            centerTitle: true,
            actions: [
              if (widget.manager && open && conv != null)
                TextButton.icon(
                  onPressed: () => _close(conv),
                  icon: const Icon(Icons.lock, color: Colors.white),
                  label: Text(tr('داخستن'), style: const TextStyle(color: Colors.white)),
                ),
            ],
          ),
          body: Column(children: [
            if (widget.manager && conv != null)
              Container(
                width: double.infinity,
                color: Colors.teal.shade50,
                padding: const EdgeInsets.all(8),
                child: Text('📞 ${conv['patientPhone'] ?? ''}', textAlign: TextAlign.center),
              ),
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: ContactService.streamMessages(_id!),
                builder: (context, ms) {
                  if (ms.hasError) return Center(child: Text(tr('هەڵە: {0}', [ms.error])));
                  if (!ms.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
                  final docs = ms.data!.docs;
                  if (conv != null && (widget.manager ? conv['unreadManager'] == true : conv['unreadPatient'] == true)) {
                    ContactService.markRead(_id!, byManager: widget.manager);
                  }
                  return ListView(
                    reverse: true,
                    padding: const EdgeInsets.all(12),
                    children: [for (final d in docs.reversed) _bubble(d.id, d.data(), open: open)],
                  );
                },
              ),
            ),
            if (!open && conv != null)
              Container(
                width: double.infinity,
                color: Colors.grey.shade300,
                padding: const EdgeInsets.all(12),
                child: Text(tr('🔒 ئەم گفتوگۆیە لەلایەن بەڕێوەبەرەوە داخرا.'), textAlign: TextAlign.center),
              ),
            if (open && !canWrite)
              Container(
                width: double.infinity,
                color: Colors.orange.shade50,
                padding: const EdgeInsets.all(12),
                child: Text(tr('⏳ ڕەخنەکەت نێردرا. چاوەڕێی وەڵامی بەڕێوەبەر بە.'), textAlign: TextAlign.center),
              ),
          ]),
          bottomNavigationBar: canWrite ? _composer(conv) : null,
        );
      },
    );
  }
}

// ================================================================ بەڕێوەبەر: سندوقی نامەکان
class ManagerInboxScreen extends StatelessWidget {
  final int initialTab;
  const ManagerInboxScreen({super.key, this.initialTab = 0});

  Widget _list(String type) => _ManagerConvList(type: type);

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          backgroundColor: _teal,
          title: Text(tr('نامەکانی نەخۆشەکان')),
          centerTitle: true,
          bottom: TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [Tab(icon: const Icon(Icons.chat), text: tr('چات')), Tab(icon: const Icon(Icons.rate_review), text: tr('ڕەخنە و گلەیی'))],
          ),
        ),
        body: TabBarView(children: [_list(ContactService.typeChat), _list(ContactService.typeComplaint)]),
      ),
    );
  }
}

class _ManagerConvList extends StatefulWidget {
  final String type;
  const _ManagerConvList({required this.type});
  @override
  State<_ManagerConvList> createState() => _ManagerConvListState();
}

class _ManagerConvListState extends State<_ManagerConvList> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = ContactService.streamManagerConversations(widget.type);
  bool _showClosed = false;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text(tr('هەڵە: {0}', [snap.error])));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: _teal));
        final docs = snap.data!.docs.where((d) => (d.data()['status'] == 'open') != _showClosed).toList()
          ..sort((a, b) {
            final ua = a.data()['unreadManager'] == true ? 1 : 0, ub = b.data()['unreadManager'] == true ? 1 : 0;
            if (ua != ub) return ub - ua;
            return _ms(b.data()['lastAt']).compareTo(_ms(a.data()['lastAt']));
          });
        return ListView(padding: const EdgeInsets.all(12), children: [
          Row(children: [
            ChoiceChip(label: Text(tr('کراوە')), selected: !_showClosed, onSelected: (_) => setState(() => _showClosed = false)),
            const SizedBox(width: 8),
            ChoiceChip(label: Text(tr('داخراوە')), selected: _showClosed, onSelected: (_) => setState(() => _showClosed = true)),
          ]),
          const SizedBox(height: 8),
          if (docs.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Center(child: Text(tr('هیچ نامەیەک نییە'), style: const TextStyle(color: Colors.grey)))),
          for (final d in docs) _ConvTile(id: d.id, data: d.data(), manager: true),
        ]);
      },
    );
  }
}

// ================================================================ بەڕێوەبەر: دوگمەی نامەکان (لەگەڵ ژمارەی نەخوێندراو)
class ChatInboxButton extends StatefulWidget {
  const ChatInboxButton({super.key});
  @override
  State<ChatInboxButton> createState() => _ChatInboxButtonState();
}

class _ChatInboxButtonState extends State<ChatInboxButton> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = ContactService.streamManagerUnread();
  int _last = -1;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snap) {
        final docs = snap.data?.docs ?? const [];
        final chats = docs.where((d) => d.data()['type'] == ContactService.typeChat).length;
        // نامەی نوێ لە چاتدا ← ئاگاداری یەکسەر
        if (snap.hasData) {
          if (_last >= 0 && chats > _last) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                backgroundColor: _teal,
                duration: const Duration(seconds: 6),
                content: Text(tr('💬 نامەی نوێ لە نەخۆشێکەوە')),
                action: SnackBarAction(
                  label: tr('بینین'),
                  textColor: Colors.white,
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ManagerInboxScreen())),
                ),
              ));
            });
          }
          _last = chats;
        }
        return IconButton(
          tooltip: tr('نامەکانی نەخۆشەکان'),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ManagerInboxScreen(initialTab: chats == 0 && docs.isNotEmpty ? 1 : 0))),
          icon: Badge(isLabelVisible: docs.isNotEmpty, label: Text('${docs.length}'), child: const Icon(Icons.forum)),
        );
      },
    );
  }
}
