import 'dart:convert';
import 'dart:typed_data';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'backend_config.dart';

class VitarinBackend {
  static FirebaseFirestore get db => FirebaseFirestore.instance;
  static FirebaseAuth get auth => FirebaseAuth.instance;
  static FirebaseStorage get storage => FirebaseStorage.instance;

  static bool get isReady => BackendConfig.enabled && Firebase.apps.isNotEmpty;

  static Future<void> saveDocument({required String collection, required String id, required Map<String, dynamic> data}) async {
    if (!isReady) return;
    await db.collection(collection).doc(id).set({...data, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
  }

  static Future<void> saveRegistrationRequest({required String id, required Map<String, dynamic> data}) async {
    if (!isReady) return;
    final uid = auth.currentUser?.uid;
    if (uid == null) throw FirebaseAuthException(code: 'unauthenticated', message: 'پێویستە سەرەتا هەژمار دروست بکرێت.');
    await db.collection('registrationRequests').doc(id).set({
      ...data,
      'uid': uid,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Save a service request tied to the authenticated, approved patient's UID.
  /// Identity and assignment fields are set by the app/backend, never trusted from form input.
  static Future<void> saveServiceRequest({required String id, required Map<String, dynamic> data}) async {
    if (!isReady) return;
    final user = auth.currentUser;
    if (user == null) throw FirebaseAuthException(code: 'unauthenticated', message: 'پێویستە سەرەتا بچیتە ژوورەوە.');
    final profile = await db.collection('users').doc(user.uid).get();
    final profileData = profile.data() ?? <String, dynamic>{};
    if (!profile.exists || profileData['status'] != 'approved' || profileData['role'] != 'patient') {
      throw FirebaseAuthException(code: 'permission-denied', message: 'تەنها هەژماری نەخۆشی پەسەندکراو دەتوانێت داواکاری بنێرێت.');
    }
    await db.collection('serviceRequests').doc(id).set({
      ...data,
      'patientId': user.uid,
      'patientName': (profileData['fullName'] ?? '').toString(),
      'assignedStaffId': null,
      'status': 'submitted',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<List<Map<String, dynamic>>> pendingRegistrations() async {
    if (!isReady) return [];
    final snap = await db.collection('registrationRequests').where('status', isEqualTo: 'pending').limit(200).get();
    return snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
  }

  static Future<void> reviewRegistration({required String registrationId, required bool approve, String reason = ''}) async {
    if (!isReady) return;
    final actor = auth.currentUser;
    if (actor == null) {
      throw FirebaseAuthException(code: 'unauthenticated', message: 'پێویستە بچیتە ژوورەوە.');
    }
    // Role/status changes must be performed by the trusted callable only.
    final callable = FirebaseFunctions.instance.httpsCallable('reviewRegistration');
    final result = await callable.call(<String, dynamic>{
      'registrationId': registrationId,
      'decision': approve ? 'approved' : 'rejected',
      'reason': reason.trim(),
    });
    final data = result.data;
    if (data is! Map || data['ok'] != true ||
        data['status'] != (approve ? 'approved' : 'rejected')) {
      throw FirebaseException(
        plugin: 'cloud_functions',
        code: 'unknown',
        message: 'پەسەندکردنی تۆمار پشتڕاست نەکرایەوە.',
      );
    }
  }

  static Future<void> appendAudit({required String action, required String actorId, required Map<String, dynamic> data}) async {
    if (!isReady) return;
    await db.collection('auditLogs').add({
      'action': action,
      'actorId': actorId,
      'data': jsonDecode(jsonEncode(data)),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<String?> uploadFile({required String path, required List<int> bytes, required String contentType}) async {
    if (!isReady) return null;
    final ref = storage.ref(path);
    await ref.putData(Uint8List.fromList(bytes), SettableMetadata(contentType: contentType));
    return ref.getDownloadURL();
  }
}
