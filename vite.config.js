import { defineConfig } from 'vite';

// Firebase Web configuration is public client configuration. Environment values
// can override these defaults per deployment; never put service-account secrets here.
const firebaseDefaults = {
  VITE_FIREBASE_API_KEY: 'AIzaSyBHGt_W_I4mVLTQQvaSPlF0PYahrRm9NFI',
  VITE_FIREBASE_AUTH_DOMAIN: 'accounts-desk-15cb7.firebaseapp.com',
  VITE_FIREBASE_PROJECT_ID: 'accounts-desk-15cb7',
  VITE_FIREBASE_STORAGE_BUCKET: 'accounts-desk-15cb7.firebasestorage.app',
  VITE_FIREBASE_MESSAGING_SENDER_ID: '665021224107',
  VITE_FIREBASE_APP_ID: '1:665021224107:web:2458e6ac2592871aa093ee'
};

// Compatibility bridge for the existing interface; it rewrites its old backend
// client import to the Firebase adapter at build time. Supabase is not bundled.
export default defineConfig({
  plugins: [{
    name: 'firebase-ui-migration-bridge',
    enforce: 'pre',
    transform(source, id) {
      if (!id.endsWith('/src/main.js')) return null;
      let code = source
        .replace("import { createClient } from '@supabase/supabase-js';", "import { createClient } from './firebase-compat.js';")
        .replace('const env = import.meta.env;', `const env = { ...import.meta.env, ${Object.entries(firebaseDefaults).map(([key, value]) => `${key}: import.meta.env.${key} || ${JSON.stringify(value)}`).join(', ')} };`)
        .replace('env.VITE_SUPABASE_URL && env.VITE_SUPABASE_ANON_KEY', 'env.VITE_FIREBASE_API_KEY && env.VITE_FIREBASE_PROJECT_ID')
        .replace('createClient(env.VITE_SUPABASE_URL, env.VITE_SUPABASE_ANON_KEY,', 'createClient({ apiKey: env.VITE_FIREBASE_API_KEY, authDomain: env.VITE_FIREBASE_AUTH_DOMAIN, projectId: env.VITE_FIREBASE_PROJECT_ID, storageBucket: env.VITE_FIREBASE_STORAGE_BUCKET, messagingSenderId: env.VITE_FIREBASE_MESSAGING_SENDER_ID, appId: env.VITE_FIREBASE_APP_ID },');
      return code === source ? null : { code, map: null };
    }
  }],
  build: { sourcemap: false }
});
