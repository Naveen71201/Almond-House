import { defineConfig } from 'vite';

// Compatibility bridge while migrating the existing UI: rewrites its old backend
// import/config references at build time. The resulting app uses Firebase only.
export default defineConfig({
  plugins: [{
    name: 'firebase-ui-migration-bridge',
    enforce: 'pre',
    transform(source, id) {
      if (!id.endsWith('/src/main.js')) return null;
      let code = source
        .replace("import { createClient } from '@supabase/supabase-js';", "import { createClient } from './firebase-compat.js';")
        .replace('env.VITE_SUPABASE_URL && env.VITE_SUPABASE_ANON_KEY', 'env.VITE_FIREBASE_API_KEY && env.VITE_FIREBASE_PROJECT_ID')
        .replace('createClient(env.VITE_SUPABASE_URL, env.VITE_SUPABASE_ANON_KEY,', 'createClient({ apiKey: env.VITE_FIREBASE_API_KEY, authDomain: env.VITE_FIREBASE_AUTH_DOMAIN, projectId: env.VITE_FIREBASE_PROJECT_ID, storageBucket: env.VITE_FIREBASE_STORAGE_BUCKET, messagingSenderId: env.VITE_FIREBASE_MESSAGING_SENDER_ID, appId: env.VITE_FIREBASE_APP_ID },');
      return code === source ? null : { code, map: null };
    }
  }],
  build: { sourcemap: false }
});
