# Firebase project setup

The Firebase project ID is `accounts-desk-15cb7`.

## 1. Complete the Firebase Web app configuration

1. Open [Firebase Console](https://console.firebase.google.com/project/accounts-desk-15cb7/settings/general).
2. Under **Your apps**, open or add a **Web app**.
3. Copy these public browser values:
   - `apiKey`
   - `authDomain` — normally `accounts-desk-15cb7.firebaseapp.com`
   - `projectId` — `accounts-desk-15cb7`
   - `storageBucket` — normally `accounts-desk-15cb7.firebasestorage.app`
   - `messagingSenderId`
   - `appId`
4. Copy `.env.example` to `.env` and replace the remaining placeholders locally. When deploying, enter the same six values in Netlify or Vercel environment variables.

These values are public Firebase client configuration. Never add a service-account private key or `service_account` JSON to this repository or website.

## 2. Enable Firebase services

1. Open **Authentication → Sign-in method** and enable **Email/Password**.
2. Open **Authentication → Settings → Authorized domains** and add the final hosting domain after deployment.
3. Open **Firestore Database** and create a database.
4. Open **Storage** and get started.
5. Keep this repository's `firestore.rules` and `storage.rules` deployed. Do not disable Firebase Security Rules.

## 3. Deploy locally

```bash
npm install
npm run build
npm install -g firebase-tools
firebase login
firebase use accounts-desk-15cb7
firebase deploy --only firestore:rules,storage,functions,hosting
```

Cloud Functions require a billing-enabled Firebase project. Set a budget alert before enabling billing. Deploying rules and hosting may work under the Spark plan, but Function availability and quotas are subject to the current Firebase plan.

## 4. Create team roles

1. Add users in **Authentication → Users**.
2. In **Firestore → profiles**, find the document whose ID is the user's Authentication UID.
3. Set `display_name` and `role` (`uploader`, `poster`, or `admin`). New users normally receive `uploader` automatically.
4. Do not create or change users by exposing a privileged credential in the browser.

## 5. Important test status

The repository is configured with project ID `accounts-desk-15cb7`, but the live site is not connected until the remaining Web app values are supplied and Firebase services are deployed. The build, Firebase deployment and role tests have not been run by this assistant. Real-invoice extraction/OCR is not implemented and remains unverified.
