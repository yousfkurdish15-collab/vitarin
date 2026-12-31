// Push بۆ بەڕێوەبەر: هەر ئاگادارییەکی نوێ لە notifications کە بۆ بەڕێوەبەرە
// (audience: 'managers'، یان recipientUid ی بەڕێوەبەرێک لە admins) دەنێردرێت بۆ
// تۆکنەکانی fcmTokens/{uid}. تەنها بەڕێوەبەر (نەک نەخۆش و ستاف) Push وەردەگرێت.
const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
admin.initializeApp();
const db = admin.firestore();

exports.pushManagers = functions
  .runWith({ memory: '256MB', timeoutSeconds: 30, maxInstances: 2 })
  .firestore.document('notifications/{id}')
  .onCreate(async (snap) => {
    const n = snap.data() || {};
    let uids = [];
    if (n.audience === 'managers') {
      uids = (await db.collection('admins').get()).docs.map((d) => d.id);
    } else if (n.recipientUid) {
      const a = await db.collection('admins').doc(n.recipientUid).get();
      if (a.exists) uids = [n.recipientUid];
    }
    for (const uid of uids) {
      const ref = db.collection('fcmTokens').doc(uid);
      const t = await ref.get();
      const tokens = (t.exists && t.data().tokens) || [];
      if (!tokens.length) continue;
      const res = await admin.messaging().sendEachForMulticast({
        tokens,
        notification: { title: String(n.title || 'ڤیتارین'), body: String(n.body || '') },
        android: { priority: 'high', notification: { sound: 'default' } },
        webpush: { fcmOptions: { link: 'https://yousfkurdish15-collab.github.io/vitarin/' } },
      });
      const bad = [];
      res.responses.forEach((r, i) => {
        const c = r.error && r.error.code;
        if (c === 'messaging/registration-token-not-registered' || c === 'messaging/invalid-registration-token') bad.push(tokens[i]);
      });
      if (bad.length) await ref.update({ tokens: admin.firestore.FieldValue.arrayRemove(...bad) });
    }
  });
