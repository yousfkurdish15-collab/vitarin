# Firebase registration connection

This version connects the registration flow to Firebase Authentication and Cloud Firestore.

## Connected
- Email/password account creation.
- Google account creation path.
- Phone OTP verification and phone linking during registration.
- Pending user profile in `users`.
- Registration request in `registrationRequests`.
- Manager/admin registration review through Firestore rules.
- Approved/rejected status is written to both the registration request and the user profile.
- Registration review audit log.
- Manager control page loads pending registration requests from Firestore.
- Staff sign-in uses Firebase email/password and verifies the approved role.

## Important current limitation
Cloud Storage is not required for the registration core. Profile/document images remain local until Storage is enabled on a paid Firebase plan; the production file-upload step should be enabled later when Storage is available.

The Firebase client configuration is connected to project `vitarin`. Server secrets are not stored in the Flutter client.
