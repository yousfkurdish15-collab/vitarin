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
open(sys.argv[2], 'w', encoding='utf-8').write(
"""import 'package:firebase_core/firebase_core.dart';

// ئۆتۆماتیکی لە firebase-config.txt دروست کراوە
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => const FirebaseOptions(
%s      );
}
""" % args)
print('firebase_options.dart OK')
