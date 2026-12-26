// media_widgets.dart
// وێنە و دەنگ (ڤۆیس) بۆ چات و فریاکەوتن. هەموویان بە Blob لە Firestore هەڵدەگیرێن (پلانی بەخۆڕایی).
import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';

import 'tr.dart';

const int maxMediaBytes = 700 * 1024; // سنووری یەک بەڵگەنامەی Firestore ١ مێگابایتە
const int maxVoiceSeconds = 60;

class VoiceClip {
  final Uint8List bytes;
  final String mime;
  final int seconds;
  const VoiceClip(this.bytes, this.mime, this.seconds);
}

// وێنە هەڵبژاردن (بچووک دەکرێتەوە). null = هەڵنەبژێردرا یان زۆر گەورەیە.
Future<Uint8List?> pickSmallImage(BuildContext context, {ImageSource source = ImageSource.gallery}) async {
  try {
    final x = await ImagePicker().pickImage(source: source, imageQuality: 55, maxWidth: 1280, maxHeight: 1280);
    if (x == null) return null;
    final bytes = await x.readAsBytes();
    if (bytes.length > maxMediaBytes) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('وێنەکە زۆر گەورەیە')), backgroundColor: Colors.red));
      }
      return null;
    }
    return bytes;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red));
    }
    return null;
  }
}

// دوگمەی تۆمارکردنی دەنگ: یەکەم کرتە دەست پێدەکات، دووەم کرتە ڕایدەگرێت.
class VoiceRecordButton extends StatefulWidget {
  final void Function(VoiceClip clip) onRecorded;
  final Color color;
  const VoiceRecordButton({super.key, required this.onRecorded, this.color = const Color(0xFF2C7A7B)});

  @override
  State<VoiceRecordButton> createState() => _VoiceRecordButtonState();
}

class _VoiceRecordButtonState extends State<VoiceRecordButton> {
  final _rec = AudioRecorder();
  bool _recording = false;
  int _seconds = 0;
  Timer? _timer;
  String _mime = 'audio/webm';

  void _snack(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), backgroundColor: Colors.red));
  }

  Future<void> _start() async {
    try {
      if (!await _rec.hasPermission()) {
        _snack(tr('ڕێگەی مایکرۆفۆن نەدرا'));
        return;
      }
      var encoder = AudioEncoder.opus;
      _mime = 'audio/webm';
      if (!await _rec.isEncoderSupported(encoder)) {
        encoder = AudioEncoder.aacLc;
        _mime = 'audio/mp4';
      }
      await _rec.start(RecordConfig(encoder: encoder, bitRate: 32000, numChannels: 1), path: '');
      setState(() {
        _recording = true;
        _seconds = 0;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _seconds++);
        if (_seconds >= maxVoiceSeconds) _stop();
      });
    } catch (e) {
      _snack(tr('هەڵە: {0}', [e]));
    }
  }

  Future<void> _stop() async {
    _timer?.cancel();
    try {
      final path = await _rec.stop();
      if (mounted) setState(() => _recording = false);
      if (path == null || path.isEmpty) return;
      final bytes = await XFile(path).readAsBytes();
      if (bytes.length > maxMediaBytes) {
        _snack(tr('دەنگەکە زۆر درێژە'));
        return;
      }
      widget.onRecorded(VoiceClip(bytes, _mime, _seconds));
    } catch (e) {
      if (mounted) setState(() => _recording = false);
      _snack(tr('هەڵە: {0}', [e]));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _rec.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_recording) {
      return TextButton.icon(
        onPressed: _stop,
        icon: const Icon(Icons.stop_circle, color: Colors.red, size: 28),
        label: Text('${tr('ڕاگرتن')} $_seconds/$maxVoiceSeconds', style: const TextStyle(color: Colors.red)),
      );
    }
    return IconButton(
      tooltip: tr('تۆمارکردنی دەنگ'),
      onPressed: _start,
      icon: Icon(Icons.mic, color: widget.color),
    );
  }
}

// لێدانی دەنگی تۆمارکراو
class VoicePlayer extends StatefulWidget {
  final Uint8List bytes;
  final String mime;
  final Color color;
  const VoicePlayer({super.key, required this.bytes, required this.mime, this.color = const Color(0xFF2C7A7B)});

  @override
  State<VoicePlayer> createState() => _VoicePlayerState();
}

class _VoicePlayerState extends State<VoicePlayer> {
  final _player = AudioPlayer();
  bool _playing = false;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _sub = _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playing = false);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    try {
      if (_playing) {
        await _player.stop();
        setState(() => _playing = false);
      } else {
        await _player.play(BytesSource(widget.bytes, mimeType: widget.mime));
        setState(() => _playing = true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('هەڵە: {0}', [e])), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: _toggle,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(_playing ? Icons.stop_circle : Icons.play_circle_fill, color: widget.color, size: 30),
          const SizedBox(width: 6),
          Text(tr('🎤 دەنگ'), style: TextStyle(color: widget.color, fontWeight: FontWeight.bold)),
        ]),
      ),
    );
  }
}

void showImageFull(BuildContext context, Uint8List bytes) {
  showDialog(context: context, builder: (_) => Dialog(child: InteractiveViewer(child: Image.memory(bytes))));
}
