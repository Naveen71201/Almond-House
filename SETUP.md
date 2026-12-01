# One-page setup and hosting guide

## 1. Create your Supabase workspace

1. Go to [supabase.com](https://supabase.com), create an account, and choose **New project**. Name it `almond-house-accounts-desk`, select a nearby region, and set a strong database password. Save that password privately; it is not used in the website.
2. In your project, open **SQL Editor → New query**. Open `supabase/schema.sql` in this repository, copy all of it, paste it into the editor and click **Run**. This creates the tables, permissions, workflow functions and private file bucket. It is designed to be safe to run again.
3. In **Project Settings → API** (or **Data API**), copy the **Project URL** and the **publishable key** (older projects call this the `anon` key). The website uses only this public key; database rules protect the data. **Never copy a `service_role` or secret key into this repository or hosting variables.**
4. In **Authentication → Providers → Email**, keep email/password enabled. In **Authentication → URL Configuration**, add your local URL while testing and your final website URL after hosting. For private staff access, turn off public sign-ups in **Authentication → Settings**. User invitations can be sent from **Authentication → Users → Add user**.
5. Create each team login. In **Table Editor → profiles**, set `display_name` and `role` for each user. Available roles are `uploader`, `poster`, and `admin`. The first admin must be assigned by a trusted project owner in the SQL Editor after creating that user's Auth account, for example:

   ```sql
   update public.profiles
   set role = 'admin', display_name = 'Accounts Manager'
   where id = (select id from auth.users where email = 'manager@example.com');
   ```

   Repeat with `poster` for the posting person and `uploader` for uploaders. Access is enforced by database RLS and workflow functions; never give the service key to staff.

## 2. Deploy the site on Netlify (free tier available; plan limits apply)

1. Sign in at [netlify.com](https://www.netlify.com) and choose **Add new site → Import an existing project → GitHub**. Authorize GitHub and select `Naveen71201/Almond-House`.
2. Set build command to `npm run build` and publish directory to `dist`.
3. In **Site configuration → Environment variables**, add `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` with the project URL and publishable/anon key from step 1. They are public browser configuration, not secrets. Never add a service role key.
4. Deploy. Visit the generated site URL. Add that exact URL to Supabase **Authentication → URL Configuration** as the Site URL and an allowed redirect URL. Redeploy after any environment variable change.
5. Sign in using the invited account. Supabase's free plan has usage/storage limits and may pause inactive projects; review the current Supabase and Netlify plan pages before relying on them for business-critical records.

## 3. Go-live checklist

- Use a company-controlled email, restrict account creation, and assign only the minimum roles.
- Upload a few non-sensitive sample files first. Confirm the right users can sign in and that an uploader cannot post or delete. A poster/admin can start and post work, and an admin can delete. Confirm two signed-in browsers see record updates without reloading.
- Set up a custom domain and HTTPS through Netlify if desired. Set the final domain in Supabase Auth URLs.
- Keep an independent backup plan. The **Backup** button downloads invoice record data only. It does not back up the original files, comments, payments, authentication accounts, or database configuration. Restore is not implemented. Use Supabase's supported database/storage backup options for complete recovery.
- Do not upload confidential production invoices until the company has reviewed Supabase's terms, access, retention, privacy and backup arrangements. Browser file checks validate common file signatures but do not scan malware. OCR, invoice accuracy, GSTIN validation, approvals and several requested workflow features are not included yet; see README before operational use.

## Limits and testing honesty

This repository contains deployable source, but this assistant did not run `npm install`, compile the build, create a Supabase project, publish a live website, or test real user accounts/invoices. No test results are claimed. File extraction and real-invoice accuracy are **unverified and not implemented**. Before go-live, run `npm install && npm run build`, apply the SQL to a disposable Supabase project, and conduct the checklist above with representative test files and each role.
