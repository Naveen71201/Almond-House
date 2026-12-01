# Almond House Accounts Desk

A small-team supplier invoice register for Almond House Private Limited, built with Vite and Supabase. It includes email/password sign-in, role-aware database permissions, a private document bucket, live invoice updates, work-status actions, posting references, comments, partial payments, CSV export and a record backup.

## Run locally

1. Install Node.js 20 or newer.
2. Copy `.env.example` to `.env` and fill in the Supabase project URL and publishable/anon key.
3. Run `npm install`, then `npm run dev`.
4. Open the local URL printed by Vite.

Follow [SETUP.md](SETUP.md) for a plain-language first-time deployment guide. Run `npm run build` before publishing. The deployable static site is generated in `dist/`.

## Current implementation boundaries

This version is a working starting point for the core invoice desk, not a fully validated accounting or document-understanding product. It does **not** yet implement OCR/PDF text extraction, field confidence scores, GSTIN checksum validation, Excel row-to-invoice import, duplicate detection, invoice field editing after creation, tags/assignment UI, mentions/notifications, approvals, activity-history UI, full folder-tree grouping, custom date ranges, or backup restore. Uploads are one file per record; bulk multi-file upload is not enabled. The SQL schema includes some groundwork for roles, comments and payments, but features not exposed in the UI should not be treated as delivered. Real-invoice extraction accuracy is unverified because extraction is not implemented.

File type checks in the browser are usability checks, not a substitute for server-side malware scanning. Supabase Storage limits and plan quotas apply. See setup guide for security and operational notes.
