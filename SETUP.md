# Firebase project setup

Project `accounts-desk-15cb7` and its Firebase Web app configuration are now included as public client configuration in the repository. You do not need to send these values again. Firebase web API keys are not service-account credentials; restrict the API key in Google Cloud if appropriate, and never commit a service-account private key.

## Enable services and deploy

1. In [Firebase Console](https://console.firebase.google.com/project/accounts-desk-15cb7/overview), enable **Authentication → Sign-in method → Email/Password**, create a **Firestore Database**, and enable **Storage**. Add the final hosting domain under Authentication's **Authorized domains**.
2. Install Node.js 20+ and the Firebase CLI. In a terminal at the repository root, run:

   ```bash
   npm install
   firebase login
   firebase use accounts-desk-15cb7
   npm run build
   firebase deploy --only firestore:rules,storage,functions,hosting
   ```

3. Firebase Functions may require the Blaze billing plan. Review Firebase pricing and set a budget alert before enabling billing. Ensure Firebase's default bucket exists and is on a supported plan before deploying Storage rules.
4. Add accounts in Firebase Authentication. New users receive an uploader profile. Bootstrap the first admin by creating Firestore document `profiles/{AUTH_UID}` with `display_name` (string) and `role` (string, `admin`). Thereafter use trusted admin role management.
5. Visit the Firebase Hosting URL and test with sample invoices and separate uploader/poster/admin logins before any production records.

The repository configuration is set, but Firebase services still have to be enabled and deployment must be run from an authenticated terminal. This assistant has not logged in to your Google account, deployed, or run the build or live role tests. OCR/extraction, GSTIN validation, Excel row import, multi-file upload, duplicate detection, editing, mentions, approval, activity UI, folder grouping, custom date ranges and restore are not implemented. Invoice extraction accuracy is unverified.
