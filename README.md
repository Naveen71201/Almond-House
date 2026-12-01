# Almond House Accounts Desk

Supplier invoice register for Almond House Private Limited, built with Vite and Firebase Authentication, Cloud Firestore, Cloud Storage and callable Cloud Functions. The repository is associated locally with Firebase project `accounts-desk-15cb7`.

## Before deployment

The Firebase Web app API key and app ID are still required. Copy `.env.example` to `.env`, replace the placeholders, and run:

```bash
npm install
npm run build
firebase login
firebase use accounts-desk-15cb7
firebase deploy --only firestore:rules,storage,functions,hosting
```

Cloud Functions require a billing-enabled project. Follow [SETUP.md](SETUP.md) for the click-by-click process.

## Delivery limits

OCR and real-invoice extraction, GSTIN validation, Excel row import, duplicate detection, multi-file uploads, field editing, mentions, approvals, tags/assignment UI, full activity UI, folder grouping, custom date ranges and backup restore are not implemented. Live Firebase deployment and real-user testing have not been performed here.
