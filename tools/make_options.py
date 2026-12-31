# firebase-config.txt (کۆدی firebaseConfig لە Firebase Console) دەگۆڕێت بۆ lib/firebase_options.dart
import re, sys
text = open(sys.argv[1], encoding='utf-8').read()
def val(key, required=True):
    m = re.search(key + r'\s*[:=]\s*["\']([^"\']+)["\']', text)
    if not m and required:
        sys.exit('firebase-config.txt: "%s" نەدۆزرایەوە' % key)
    return m.group(1) if m else None
keys = {
    'apiKey': val('apiKey'), 'appId': val('appId'), 'messagingSenderId': val('messagingSenderId'),
    'projectId': val('projectId'), 'authDomain': val('authDomain', False),
    'storageBucket': val('storageBucket', False), 'measurementId': val('measurementId', False),
}
args = ''.join("      %s: '%s',\n" % (k, v) for k, v in keys.items() if v)
# Push (ئارەزوومەندانە): کلیلی VAPID بۆ وێب و ناسنامەی ئەپی ئەندرۆید لە Firebase
vapid = val('vapidKey', False) or ''
android_id = val('androidAppId', False) or ''
android_key = val('androidApiKey', False) or keys['apiKey']
akeys = dict(keys, appId=android_id, apiKey=android_key, authDomain=None, measurementId=None)
aargs = ''.join("      %s: '%s',\n" % (k, v) for k, v in akeys.items() if v)
open(sys.argv[2], 'w', encoding='utf-8').write(
"""import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

// ئۆتۆماتیکی لە firebase-config.txt دروست کراوە
class DefaultFirebaseOptions {
  static const String vapidKey = '%s';
  static const bool androidReady = %s;

  static FirebaseOptions get currentPlatform =>
      (!kIsWeb && androidReady && defaultTargetPlatform == TargetPlatform.android) ? _android : _web;

  static const FirebaseOptions _web = FirebaseOptions(
%s      );

  static const FirebaseOptions _android = FirebaseOptions(
%s      );
}
""" % (vapid, 'true' if android_id else 'false', args, aargs if android_id else args))
print('firebase_options.dart OK')
