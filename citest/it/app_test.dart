import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart' hide FirebaseService;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:vitarin/app_store.dart';
import 'package:vitarin/catalog.dart';
import 'package:vitarin/contact_screens.dart';
import 'package:vitarin/contact_service.dart';
import 'package:vitarin/firebase_service.dart';
import 'package:vitarin/manager_dashboard_screen.dart';

UserAccount p(String name, String phone, [String email = '']) => UserAccount(name: name, phone: phone, email: email, age: '30', gender: 'male');
Future<void> denied(Future<void> Function() f, String what) async {
  try { await f(); } on FirebaseException catch (e) { expect(e.code, 'permission-denied', reason: what); return; }
  fail('should be denied: $what');
}
Future<void> settle(WidgetTester t, [int n = 25]) async { for (var i = 0; i < n; i++) { await t.pump(const Duration(milliseconds: 100)); } }

void main() {
  final b = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Future<void> manager() async => expect((await FirebaseService.signInManager('boss@test.app', 'boss1234')).result, AuthResult.manager);
  Future<UserAccount> load(String uid) async => UserAccount.fromMap(uid, (await FirebaseService.users.doc(uid).get()).data()!);
  Widget app(Widget w) => MaterialApp(theme: ThemeData(colorSchemeSeed: const Color(0xFF2C7A7B), appBarTheme: const AppBarTheme(foregroundColor: Colors.white)), home: Directionality(textDirection: TextDirection.rtl, child: w), builder: (c, ch) => Directionality(textDirection: TextDirection.rtl, child: ch!));

  testWidgets('flows', (t) async {
    await Firebase.initializeApp(options: const FirebaseOptions(apiKey: 'fake', appId: '1:1:web:1', messagingSenderId: '1', projectId: 'demo-vitarin'));
    await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
    FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8080);
    Catalog.start();

    // register, chat, edit, delete
    var r = await FirebaseService.registerPatient(p('ئازاد کەریم عەلی', '07701111111', 'azad@test.com'), 'abc123');
    expect(r.result, AuthResult.ok, reason: '${r.message}');
    final a = r.account!;
    final conv = await ContactService.startConversation(a, 'chat', text: 'سڵاو هەڵە');
    final c = (await ContactService.conversations.doc(conv).get()).data()!;
    await ContactService.sendMessage(conv, c, fromManager: false, text: 'دووەم');
    var ms = (await ContactService.messagesOf(conv).orderBy('createdAt').get()).docs;
    await ContactService.editMessage(conv, ms[1].id, 'دووەم ڕاست');
    expect((await ContactService.conversations.doc(conv).get()).data()!['lastText'], 'دووەم ڕاست');
    await denied(() => ms[1].reference.update({'fromManager': true}), 'change other fields');
    await ContactService.deleteMessage(conv, ms[1].id);
    expect((await ContactService.conversations.doc(conv).get()).data()!['lastText'], 'سڵاو هەڵە');
    await denied(() => FirebaseService.phoneAccounts.doc('07701111111').set({'gen': 5}), 'patient gen');
    await denied(() => FirebaseService.blockedEmails.doc('x@y.z').set({'a': 1}), 'patient block');
    await denied(() => FirebaseService.users.doc(a.uid).update({'archived': true}), 'patient archive');
    await denied(() => FirebaseService.users.doc(a.uid).delete(), 'patient delete');
    await FirebaseService.addFile(a, 'فایلی تاقیکردنەوە', null);
    await FirebaseService.signOut();

    // manager replies; patient can not touch manager message
    await manager();
    await ContactService.sendMessage(conv, c, fromManager: true, text: 'وەڵام');
    ms = (await ContactService.messagesOf(conv).orderBy('createdAt').get()).docs;
    final mgrMsg = ms.last;
    await denied(() => ContactService.editMessage(conv, ms.first.id, 'x'), 'manager edits patient text');
    await FirebaseService.signOut();
    expect((await FirebaseService.signIn('07701111111', 'abc123')).result, AuthResult.ok);
    await denied(() => mgrMsg.reference.delete(), 'patient deletes manager msg');
    await denied(() => ContactService.editMessage(conv, mgrMsg.id, 'x'), 'patient edits manager msg');
    await t.pumpWidget(app(ConversationScreen(account: a, type: 'chat', convId: conv, manager: false)));
    await settle(t);
    expect(find.byIcon(Icons.more_vert), findsOneWidget);
    await t.tap(find.byIcon(Icons.more_vert)); await settle(t, 10);
    await b.takeScreenshot('chat');
    await t.tap(find.text('ڕاستکردنەوە')); await settle(t, 10);
    await t.enterText(find.byType(TextField).last, 'سڵاو ڕاست'); await t.tap(find.text('پاشەکەوتکردن')); await settle(t);
    expect(find.text('سڵاو ڕاست'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await FirebaseService.signOut();

    // archive via UI, still can log in, restore
    await manager();
    await t.pumpWidget(app(const ManagerDashboardScreen())); await settle(t);
    await b.takeScreenshot('users');
    await t.tap(find.byIcon(Icons.delete_forever).first); await settle(t, 10);
    await b.takeScreenshot('trash');
    await t.tap(find.text('بۆ ئەرشیف')); await settle(t);
    expect((await load(a.uid)).archived, true);
    await t.tap(find.text('ئەرشیف')); await settle(t, 10); await b.takeScreenshot('archive');
    await t.pumpWidget(const SizedBox());
    await FirebaseService.signOut();
    expect((await FirebaseService.signIn('07701111111', 'abc123')).result, AuthResult.ok);
    await FirebaseService.signOut();
    await manager();
    await FirebaseService.archiveUser(await load(a.uid), false);
    final f = (await FirebaseService.files.get()).docs.first;
    await FirebaseService.archiveFile(f.id, 'x', true);

    // delete everything via UI, then register again with other password, same email
    await t.pumpWidget(app(const ManagerDashboardScreen())); await settle(t);
    await t.tap(find.byIcon(Icons.delete_forever).first); await settle(t, 10);
    await t.tap(find.text('سڕینەوە')); await settle(t, 60);
    expect((await FirebaseService.users.doc(a.uid).get()).exists, false);
    expect((await ContactService.conversations.get()).docs, isEmpty);
    expect((await FirebaseService.files.get()).docs, isEmpty);
    await t.pumpWidget(const SizedBox());
    await FirebaseService.signOut();
    expect((await FirebaseService.signIn('07701111111', 'abc123')).result, AuthResult.wrongCredentials);
    r = await FirebaseService.registerPatient(p('ئازاد کەریم عەلی', '07701111111', 'azad@test.com'), 'new456');
    expect(r.result, AuthResult.ok, reason: 're-register ${r.message}');
    final a2 = r.account!.uid;
    await FirebaseService.signOut();
    expect((await FirebaseService.signIn('07701111111', 'new456')).result, AuthResult.ok);
    await FirebaseService.signOut();

    // block: phone and email banned, same name free
    await manager();
    await FirebaseService.blockUser(await load(a2));
    await t.pumpWidget(app(const ManagerDashboardScreen())); await settle(t);
    await t.tap(find.text('بلۆک')); await settle(t, 10);
    expect(find.text('ئازاد کەریم عەلی'), findsOneWidget);
    expect(find.byIcon(Icons.delete_forever), findsNothing);
    await b.takeScreenshot('blocked');
    await t.pumpWidget(const SizedBox());
    await FirebaseService.signOut();
    expect((await FirebaseService.signIn('07701111111', 'new456')).result, AuthResult.blocked);
    expect((await FirebaseService.registerPatient(p('کەسی تر یەک', '07701111111'), 'abc123')).result, AuthResult.blocked);
    expect((await FirebaseService.registerPatient(p('کەسی تر دوو', '07702222222', 'azad@test.com'), 'abc123')).result, AuthResult.blocked);
    r = await FirebaseService.registerPatient(p('ئازاد کەریم عەلی', '07703333333'), 'abc123');
    expect(r.result, AuthResult.ok, reason: 'same name ${r.message}');
    await FirebaseService.signOut();
    await manager();
    await FirebaseService.unblockUser(await load(a2));
    await FirebaseService.signOut();
    expect((await FirebaseService.signIn('07701111111', 'new456')).result, AuthResult.ok);

    // legacy: deleted before this change
    await FirebaseService.signOut();
    r = await FirebaseService.registerPatient(p('کۆن سڕاوە یەک', '07704444444'), 'abc123');
    await FirebaseService.signOut();
    await manager();
    await FirebaseService.users.doc(r.account!.uid).delete();
    await FirebaseService.audit('سڕینەوەی بەکارهێنەر لەگەڵ هەموو داتاکەی', 'کۆن سڕاوە یەک (07704444444)');
    await FirebaseService.freeOldDeletedPhones();
    await FirebaseService.signOut();
    r = await FirebaseService.registerPatient(p('کۆن سڕاوە یەک', '07704444444'), 'zzz999');
    expect(r.result, AuthResult.ok, reason: 'legacy ${r.message}');
    await FirebaseService.signOut();
    // ignore: avoid_print
    print('ALL FLOWS OK');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
