# Vitarin (ڤیتارین) — handoff for Claude Code

Reply to the owner (Ahmed, the manager) in **Sorani Kurdish**. He works mostly from mobile and doesn't code himself.

## Project
- Flutter health app for home nursing. Roles: patient, staff (nurse, rotating resident, specialist doctor, lab, admin), and one manager.
- Backend: Firebase, free **Spark** plan for now (Auth with email/password, phone mapped to `9647XXXXXXXXX@vitarin.app`. Optional real email: `emailLogins/{email}` maps it to the account; email login works only after `verified` is set by opening a free email sign-in link (Email link provider must be on). SMS code at registration and forgot-password is built but off (`smsVerificationEnabled = false`) because SMS needs Blaze (billing-not-enabled); Firestore). Images are stored as small Firestore Blobs. No Storage, Functions or push until publish, when it moves to Blaze.
- Source: `lib/`, `tools/make_options.py`, `firestore.rules` at the repo root. `firebase_options.dart` is generated from `firebase-config.txt` during the GitHub build.
- Goal now: a **web link** via GitHub Pages (`.github/workflows/deploy.yml`: `flutter create --platforms=web`, then copy the repo's `lib`, `assets` and `pubspec.yaml`, then `flutter pub get`, then `flutter build web`, then deploy to Pages). Later it may move to Firebase Hosting with a custom domain.
- Built for the first time on 2026-12-20 with Flutter 3.50.3: `flutter analyze` shows 0 errors and 0 warnings, and `flutter build web` succeeds.

## Owner's decisions (follow these)
- Nurses see only the last 2 days of patient history. The manager sees 3 years. An admin sees it only when the manager grants `canViewArchive`.
- Patient files are kept for 3 years (`retainUntil`). Owner update 2026-12-26: the **manager** may delete anything at any time (users with all their data, visit files with visits/billing/lab/payments, personal files, catalog items); every delete is written to the logs. `activityLogs` and `auditLogs` stay undeletable.
- Patients get access immediately after registering. Staff registration stays pending until the manager approves it and confirms or changes the role. There is no manager option in public registration. The manager account exists only via the `admins/{uid}` collection, created in the Console.
- Staff registration has **no ID photo**, to keep costs down.
- Admin logs in with phone, password and a separate **admin code** that the manager sets per admin (`adminCodes/{uid}`, manager-only). A valid `adminSessions/{uid}` with a matching code is required by the rules.
- Lab prices can be edited **only by the manager**. Manager, admin, lab staff and the visiting nurse can view them. Patients never see them.
- Workflow: patient request (multi-service, day and hour) → manager dispatches to a specific staff member → staff accepts or rejects within 20 min (sample client-side auto-reject) → visit (vitals, procedures, meds, photos, lab tests) → payment stage → close within 15 min, otherwise a late reason is required. Follow-up types and each follow-up day count as a new visit in the same file. After closing, the file stays visible to the patient and manager but is closed for staff.
- Billing (2026-12-25): each visit has `cases/{id}/billing/{visitId}` (items name+amount, total, received, receiptNo). Only manager, archive admin and that visit's staff can read it; **patients never see money or prices**. Default prices in `servicePrices/{catalogItemId}` (manager writes in the Lists tab; staff read). Lab lines use `labPrices`. A visit left in the payment stage past 15 min is auto-closed client-side (staff visit screen timer, staff/manager dashboard sweep, case detail). Every visit section has its own note (`sectionNotes`).
- Owner update 2026-12-26: treatments (services) are request-only with no price; only nurse procedures (and lab tests) carry prices. The 15-minute close window starts when the receipt is issued; on auto-close a `lateNotes/{visitId}` doc is created and the responsible staff must write the reason (banner on the staff dashboard). Every action is logged in `activityLogs` with who did it (manager only reads; screen: history icon on the manager dashboard). Deleting your own account writes `cooldowns/p_{phone}` and `cooldowns/e_{email}` for 24 h; the rules block re-registering that phone or email until then.
- Language: staff and manager have a language button in the app bar (`LanguageButton`); patients change it in Settings. The choice is saved with shared_preferences.
- Staff/manager screens use `tr('<Kurdish text>', [args])` from `lib/tr.dart` (Kurdish text is the key, `{0}` placeholders; Arabic/English in the `_tr` map). New UI text on those screens must go through `tr()` and get a map entry. Text saved to Firestore (logs, bill item names) stays Kurdish.
- Owner decision 2026-12-27 (replaces the 12-26 one): **delete is not a ban**. After the manager deletes a user, the same phone and email CAN register again. The old Firebase Auth account can't be removed on Spark, so `phoneAccounts/{phone}.gen` is increased and the login email becomes `9647….r{gen}@vitarin.app` (`authEmailForPhone`).
- **Block = ban** by phone (`blocked/{phone}`) and email (`blockedEmails/{email}`), never by name. Blocked users sit in their own «بلۆک» section until the manager unblocks them, and have no trash button there.
- Every trash button (manager only) opens `askTrash` with two choices: «بۆ ئەرشیف» (`archived: true`, restorable, does not stop login) or «سڕینەوە» (permanent, no typing). In the Lists tab archive = `active: false`.
- Chat messages: the author can edit the text (`editedAt`) or delete; the manager can delete any message; a patient only while the conversation is open. Chat notifications don't contain the message text.
- `firestore.rules` changes must be published by hand in the Firebase Console; the site deploy does not publish them.
- Contact (2026-12-26): patient Settings → «پەیوەندی بە بەڕێوەبەر» → complaint (patient writes once, manager replies and closes) or live chat. `conversations/{id}` + `messages`; photos and voice (max 60 s) as Firestore Blobs; video waits for Blaze/Storage. Manager inbox: forum icon with badge, snackbar on new chat message (in-app only, no push on Spark).
- Emergency (2026-12-26): big red «فریاکەوتنی خێرا» card at the top of the patient services-request tab (the tab the patient app opens on; owner asked: not on every tab) → `emergencies/{id}` with note, voice, photo, GPS. Manager (and admin with a valid code session) get a red banner + popup, alert on-duty staff (`onDuty/{uid}`, set by the manager), staff tap «ئامادەم», then manager/admin dispatch a staff member with an ETA the patient sees. Later: add rotating resident doctors to the same flow (they are just staff to alert).
- Patient privacy (2026-12-27): the patient never sees nurse procedures, notes, vitals or photos. In «سەردانەکانم» the patient sees only request status plus `patientTimeline` (time, service, medicines), added at each visit close. Rules: patients read `visits` only when the case has `patientCanView: true`.
- Profile has two password-locked sections (account password via `reauthenticate`): «ئەنجامی فەحسەکانم» (released lab results) and «ڕەچەتە و فەحسەکانی خۆم» (`files` the patient uploads, `kind`: prescription / result / note). The old Files tab is gone; the patient app opens on the services tab.
- Active care file (owner spec 2026-12-27, `care_service.dart`, `care_screens.dart`): after the receipt, the visit screen opens a panel: «داخستنی فایل» or «هێشتنەوەی فایل». Keep → `CarePlanScreen`:
  - (a) several-day treatment: kind (cannula / injection / dressing), medicines, daily times, days, start day, note + photos;
  - (b) surgery: connect a registered specialist (`role_specialist`, nurses may query those user docs), note + photos;
  - (c) general note + photos (`carePhotos`).
  It is saved as `carePlan` (status requested) + `followUpRequested`. The manager approves (`CareService.approvePlan`): `activeCare`, the doctor gets `careDoctorAccessUid`, and the plan medicines become the first `treatments` doc.
  - While active, the panel is not shown again until the last plan slot (`isLastVisitOfPlan`); then the same panel (close or extend).
  - Closing an active file with a doctor sets `doctorUntil` = +12 h. The manager dashboard then archives it, and the doctor's access is removed.
  - The doctor sees the file like the manager (no money), proposes `treatments` (pending), and requests `labRequests` with a time. The manager approves; a lab request becomes a new lab case (manager may create cases) that the manager dispatches.
  - Staff record each dose in `doses` (time + name). The manager has the «⚡ چالاک» filter and a schedule button (`ActiveCareScheduleScreen`: today/tomorrow slots not yet dispatched; `careDispatched` keys).
  - The active file shows locked in the patient's files section; the manager toggles `patientCanView`.
- 2-hour rule (decided 2026-12-27): when dispatching, the manager can set a visit time (`appointmentAt`). The file opens for that staff member 2 h before (`staffViewFrom`); until then they only see their own visit (rules enforce it on `visits`).
- Lab flow: requested → manager_review → approved_for_lab → results_received → result_approved → released. The patient sees results only after `released`.
- Editable lists live in `catalogItems`: treatments, chronic diseases, follow-up types, staff roles, nurse procedures.
- Unresolved, don't decide: exact admin permissions, lab role separation, the retention law.
- Keep costs minimal. Put no secrets in the code. The Firebase web config is fine to include.

## Where it lives
- GitHub: `yousfkurdish15-collab/vitarin` (Yusf's account; Claude works through collaborator `ahmadmedicine2002-art`). Pages URL: https://yousfkurdish15-collab.github.io/vitarin/
- The old October 2026 version (Storage/Functions/Messaging) is in git history before the 2026-12-25 replacement.
- Firebase project id: `vitarin`. The web config goes in `firebase-config.txt` at the repo root.
