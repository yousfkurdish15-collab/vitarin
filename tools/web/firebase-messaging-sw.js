// firebase-messaging-sw.js: پیشاندانی Push ی بەڕێوەبەر کاتێک ماڵپەڕەکە داخراوە
importScripts('https://www.gstatic.com/firebasejs/11.10.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/11.10.0/firebase-messaging-compat.js');
firebase.initializeApp({ apiKey: "AIzaSyD3Cn2q0IbeemP0nGvWV9CeM-Zmac1tcr0", projectId: "vitarin", messagingSenderId: "354170677354", appId: "1:354170677354:web:8cc5605a8803b113774213" });
const messaging = firebase.messaging();
self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  e.waitUntil(clients.matchAll({ type: 'window' }).then((list) => {
    for (const c of list) { if ('focus' in c) return c.focus(); }
    return clients.openWindow('./');
  }));
});
