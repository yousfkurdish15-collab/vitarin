import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'backend_config.dart';

class VitarinAuthService {
  static final FirebaseAuth auth = FirebaseAuth.instance;
  static final FirebaseFirestore db = FirebaseFirestore.instance;

  static Future<UserCredential> signInWithEmailPassword(String email, String password) async {
    final result = await auth.signInWithEmailAndPassword(email: email.trim(), password: password);
    await _ensureApproved(result.user!);
    return result;
  }

  static Future<UserCredential> createPendingEmailAccount({required String email, required String password}) async {
    final result = await auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
    return result;
  }

  static Future<UserCredential> signInGoogleForRegistration() async {
    final signIn = GoogleSignIn.instance;
    await signIn.initialize(
      clientId: BackendConfig.googleWebClientId.isEmpty ? null : BackendConfig.googleWebClientId,
      serverClientId: BackendConfig.googleWebClientId.isEmpty ? null : BackendConfig.googleWebClientId,
    );
    final account = await signIn.authenticate();
    final authResult = account.authentication;
    final credential = GoogleAuthProvider.credential(idToken: authResult.idToken);
    return FirebaseAuth.instance.signInWithCredential(credential);
  }

  static Future<void> createPendingUserProfile({
    required User user,
    required String role,
    required bool isStaff,
    required String fullName,
    required String phone,
    required String age,
    required String location,
    required String email,
  }) async {
    final existing = await db.collection('users').doc(user.uid).get();
    if (existing.exists && existing.data()?['status'] == 'approved') {
      throw FirebaseAuthException(code: 'already-approved', message: 'ئەم هەژمارە پێشتر پەسەندکراوە. تکایە لە بەشی چوونەژوورەوە بەکاری بهێنە.');
    }
    await db.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'role': isStaff ? role : 'patient',
      'status': 'pending',
      'fullName': fullName.trim(),
      'phone': phone.trim(),
      'age': age.trim(),
      'location': location.trim(),
      'email': email.trim(),
      'isStaff': isStaff,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> _ensureApproved(User user) async {
    final snap = await db.collection('users').doc(user.uid).get();
    if (!snap.exists || snap.data()?['status'] != 'approved') {
      await auth.signOut();
      throw FirebaseAuthException(code: 'not-approved', message: 'هەژمارەکە هێشتا پەسەند نەکراوە.');
    }
  }

  static Future<UserCredential> signInWithGoogle() async {
    final result = await signInGoogleForRegistration();
    await _ensureApproved(result.user!);
    return result;
  }


  static Future<void> sendPhoneOtpForLink({
    required String phone,
    required void Function(String verificationId, int? resendToken) codeSent,
    required void Function(FirebaseAuthException error) verificationFailed,
    required void Function(UserCredential credential) verificationCompleted,
  }) async {
    await auth.verifyPhoneNumber(
      phoneNumber: phone.trim(),
      verificationCompleted: (credential) async {
        try {
          final result = await auth.currentUser!.linkWithCredential(credential);
          verificationCompleted(result);
        } on FirebaseAuthException catch (e) {
          verificationFailed(e);
        }
      },
      verificationFailed: verificationFailed,
      codeSent: codeSent,
      codeAutoRetrievalTimeout: (verificationId) {},
    );
  }

  static Future<UserCredential> linkPhoneOtp(String verificationId, String smsCode) async {
    final user = auth.currentUser;
    if (user == null) throw FirebaseAuthException(code: 'unauthenticated', message: 'پێویستە سەرەتا هەژمار دروست بکرێت.');
    final credential = PhoneAuthProvider.credential(verificationId: verificationId, smsCode: smsCode.trim());
    return user.linkWithCredential(credential);
  }

  static Future<void> signOut() => auth.signOut();

  static Future<void> updateUserDeviceToken(String token) async {
    final user = auth.currentUser;
    if (user == null) return;
    await db.collection('users').doc(user.uid).set({'fcmToken': token, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
  }

  static Future<String> sendPhoneOtp({required String phone, required void Function(String verificationId, int? resendToken) codeSent}) async {
    String? id;
    await auth.verifyPhoneNumber(
      phoneNumber: phone.trim(),
      verificationCompleted: (credential) async { await auth.signInWithCredential(credential); },
      verificationFailed: (error) { throw error; },
      codeSent: (verificationId, resendToken) { id = verificationId; codeSent(verificationId, resendToken); },
      codeAutoRetrievalTimeout: (verificationId) { id = verificationId; },
    );
    return id ?? '';
  }

  static Future<UserCredential> verifyPhoneOtp(String verificationId, String smsCode) async {
    final credential = PhoneAuthProvider.credential(verificationId: verificationId, smsCode: smsCode.trim());
    return auth.signInWithCredential(credential);
  }
}
