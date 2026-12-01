# Almond House Accounts Desk

Supplier invoice register for Almond House Private Limited, built with Vite and Firebase Authentication, Cloud Firestore, Cloud Storage and callable Cloud Functions. The Firebase rules deny client-side invoice edits/deletes and server functions control workflow changes. No Supabase project or credentials are required by the active app.

## Local run

1. Install Node.js 20 or newer and run `npm install`.
2. Copy `.env.example` to `.env` and add your Firebase web app configuration.
3. Run `npm run dev`, then open the local URL from Vite.

See [SETUP.md](SETUP.md) for click-by-click Firebase, role setup and hosting notes. Deployable static output is generated in `dist/` by `npm run build`.

## Delivered UI/backend scope

Email/password sign-in, Firebase-backed invoice records and private file storage, role-protected workflow functions for start/post/issue/payment/reopen, comments, live Firestore updates, CSV export and invoice-record JSON backup are wired in the current implementation.

Still missing from the requested full product: OCR and extraction, confidence scores, GSTIN checksum validation, Excel row import, duplicate matching, multi-file upload, record field editing, mentions/notifications, approvals, assignment and tag management, activity-history screen, document folder grouping, custom date filters and full restore. Invoice extraction accuracy is unverified because extraction is not implemented. Firebase billing/quotas apply; Cloud Functions require a billing-enabled project. Browser file checks are not server-side antivirus.
