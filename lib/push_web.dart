// وەرگرتنی تۆکنی Push لە وێبگەڕ (فەنکشنی vitarinPushToken لە web/index.html)
import 'dart:js_interop';

@JS('vitarinPushToken')
external JSPromise<JSString?>? _vitarinPushToken(JSString vapidKey);

Future<String?> webPushToken(String vapidKey) async {
  final p = _vitarinPushToken(vapidKey.toJS);
  if (p == null) return null;
  final r = await p.toDart;
  return r?.toDart;
}
