const { onSchedule } = require('firebase-functions/v2/scheduler');
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { defineSecret, defineString } = require('firebase-functions/params');
const admin = require('firebase-admin');
admin.initializeApp();
const db = admin.firestore();
const WHATSAPP_ACCESS_TOKEN = defineSecret('WHATSAPP_ACCESS_TOKEN');
const WHATSAPP_PHONE_NUMBER_ID = defineString('WHATSAPP_PHONE_NUMBER_ID');

exports.expireStaffResponses = onSchedule('every 1 minutes', async () => {
  const now = admin.firestore.Timestamp.now();
  const snap = await db.collection('serviceRequests').where('status', '==', 'assigned').where('staffResponseDeadline', '<=', now).limit(200).get();
  const batch = db.batch();
  const managerSnap = await db.collection('users').where('role', '==', 'manager').where('status', '==', 'approved').get();
  const adminSnap = await db.collection('users').where('role', '==', 'admin').where('status', '==', 'approved').get();
  for (const doc of snap.docs) {
    batch.update(doc.ref, {status: 'returned_to_manager', assignedStaffId: null, staffResponseDeadline: null, returnedAt: now, returnReason: 'کاتی وەڵامدانەوە تەواو بوو'});
    for (const u of [...managerSnap.docs, ...adminSnap.docs]) {
      batch.set(db.collection('notifications').doc(), {targetUid: u.id, title: 'داواکاری گەڕێندرایەوە', body: 'کاتی وەڵامدانەوەی ستاف تەواو بوو.', type: 'workflow', createdAt: now, read: false});
    }
  }
  if (!snap.empty) await batch.commit();
});

exports.autoCloseVisits = onSchedule('every 1 minutes', async () => {
  const now = admin.firestore.Timestamp.now();
  const cutoff = admin.firestore.Timestamp.fromMillis(Date.now() - 15 * 60 * 1000);
  const snap = await db.collection('visits').where('status', '==', 'open').where('openedAt', '<=', cutoff).limit(200).get();
  const batch = db.batch();
  for (const doc of snap.docs) batch.update(doc.ref, {status: 'auto_closed', closedAt: now, autoClosed: true, explanationRequired: true});
  if (!snap.empty) await batch.commit();
});


exports.reviewRegistration = onCall(async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Authentication required');
  const actorRef = db.collection('users').doc(request.auth.uid);
  const actorSnap = await actorRef.get();
  const actorData = actorSnap.data() || {};
  if (actorData.status !== 'approved' || !['manager', 'admin'].includes(actorData.role)) {
    throw new HttpsError('permission-denied', 'Only approved manager/admin can review registrations');
  }
  if (actorData.role === 'admin') {
    const settingsSnap = await db.collection('settings').doc('system').get();
    if (settingsSnap.data()?.registrationProcessorUid !== request.auth.uid) {
      throw new HttpsError('permission-denied', 'This admin is not delegated to review registrations');
    }
  }

  const registrationId = String(request.data?.registrationId || '').trim();
  const decision = String(request.data?.decision || '').trim();
  const reason = String(request.data?.reason || '').trim().slice(0, 500);
  if (!registrationId || !['approved', 'rejected'].includes(decision)) {
    throw new HttpsError('invalid-argument', 'registrationId and decision are required');
  }

  const registrationRef = db.collection('registrationRequests').doc(registrationId);
  const now = admin.firestore.FieldValue.serverTimestamp();
  await db.runTransaction(async (tx) => {
    const requestSnap = await tx.get(registrationRef);
    if (!requestSnap.exists) throw new HttpsError('not-found', 'Registration request not found');
    const data = requestSnap.data() || {};
    if (data.status !== 'pending') {
      throw new HttpsError('failed-precondition', 'Registration request is no longer pending');
    }
    const uid = String(data.uid || '');
    if (!uid || uid === request.auth.uid) {
      throw new HttpsError('failed-precondition', 'Invalid registration account');
    }
    const requestedRole = String(data.role || (data.isStaff ? 'nurse' : 'patient'));
    const allowedRoles = data.isStaff === true
      ? ['nurse', 'resident', 'specialist', 'admin', 'lab']
      : ['patient'];
    if (!allowedRoles.includes(requestedRole) || requestedRole === 'manager') {
      throw new HttpsError('invalid-argument', 'Invalid requested role');
    }
    const userRef = db.collection('users').doc(uid);
    const userSnap = await tx.get(userRef);
    if (!userSnap.exists) throw new HttpsError('failed-precondition', 'User profile not found');
    const userData = userSnap.data() || {};
    if (userData.status !== 'pending' || userData.role === 'manager') {
      throw new HttpsError('failed-precondition', 'User is not pending or has a protected role');
    }
    tx.update(registrationRef, {
      status: decision,
      reviewedBy: request.auth.uid,
      reviewedAt: now,
      rejectionReason: decision === 'rejected' ? reason : null,
      updatedAt: now,
    });
    tx.update(userRef, {
      status: decision,
      ...(decision === 'approved' ? {role: requestedRole, approvedAt: now, approvedBy: request.auth.uid} : {rejectionReason: reason}),
      updatedAt: now,
    });
    tx.set(db.collection('auditLogs').doc(), {
      action: `registration_${decision}`,
      actorId: request.auth.uid,
      targetId: registrationId,
      createdAt: now,
      data: {reason},
    });
  });
  return {ok: true, status: decision};
});

exports.notifyNewRegistration = onDocumentCreated('registrationRequests/{id}', async (event) => {
  const data = event.data.data();
  const managers = await db.collection('users').where('role', '==', 'manager').where('status', '==', 'approved').get();
  const batch = db.batch();
  managers.docs.forEach(m => batch.set(db.collection('notifications').doc(), {
    targetUid: m.id, title: 'تۆمارکردنی نوێ', body: `داواکاریی تۆمارکردنی ${data.fullName || 'بەکارهێنەر'} هاتووە.`, type: 'registration', createdAt: admin.firestore.FieldValue.serverTimestamp(), read: false,
  }));
  if (!managers.empty) {
    await batch.commit();
    const tokens = managers.docs.map(d => d.data()?.fcmToken).filter(Boolean);
    if (tokens.length) {
      await admin.messaging().sendEachForMulticast({
        tokens,
        notification: {title: 'تۆمارکردنی نوێ', body: `داواکاریی تۆمارکردنی ${data.fullName || 'بەکارهێنەر'} هاتووە.`},
        data: {type: 'registration', registrationId: event.params.id},
      });
    }
  }
});

// WhatsApp messaging is intentionally not enabled in this release.
 // Configure a separately reviewed implementation only when the owner requests it.
