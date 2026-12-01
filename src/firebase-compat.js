import { initializeApp, getApps } from 'firebase/app';
import { getAuth, signInWithEmailAndPassword, signOut, onAuthStateChanged } from 'firebase/auth';
import { getFirestore, collection, doc, getDoc, getDocs, addDoc, deleteDoc, query, where, orderBy, onSnapshot } from 'firebase/firestore';
import { getStorage, ref, uploadBytes, getDownloadURL } from 'firebase/storage';
import { getFunctions, httpsCallable } from 'firebase/functions';

const result = (data = null, error = null) => ({ data, error });
const normalize = value => value?.toDate ? value.toDate().toISOString() : value;
const normalized = data => Object.fromEntries(Object.entries(data || {}).map(([key, value]) => [key, normalize(value)]));
const wrap = async fn => { try { return result(await fn()); } catch (error) { return result(null, error); } };

export function createClient(config) {
  const app = getApps().length ? getApps()[0] : initializeApp(config);
  const auth = getAuth(app), firestore = getFirestore(app), storage = getStorage(app), functions = getFunctions(app);
  return {
    auth: {
      signInWithPassword: async ({ email, password }) => wrap(async () => ({ user: (await signInWithEmailAndPassword(auth, email, password)).user })),
      signOut: async () => wrap(() => signOut(auth)),
      onAuthStateChange: callback => ({ data: { subscription: { unsubscribe: onAuthStateChanged(auth, user => callback('SIGNED_IN', user ? { user } : null)) } } }),
      getSession: async () => result(auth.currentUser ? { session: { user: auth.currentUser } } : { session: null })
    },
    from: table => new QueryAdapter(firestore, functions, table),
    rpc: async (name, args) => wrap(async () => (await httpsCallable(functions, name)(args)).data),
    storage: { from: bucket => ({
      upload: async (path, file, options = {}) => wrap(async () => {
        const uploaded = await uploadBytes(ref(storage, `${bucket}/${path}`), file, { contentType: options.contentType });
        return { path: uploaded.ref.fullPath };
      }),
      createSignedUrl: async path => wrap(async () => ({ signedUrl: await getDownloadURL(ref(storage, `${bucket}/${path}`)) }))
    }) },
    channel: () => new RealtimeAdapter(firestore),
    removeChannel: channel => channel?.unsubscribe?.()
  };
}

class QueryAdapter {
  constructor(db, functions, table) { this.db = db; this.functions = functions; this.table = table; this.filters = []; this.sort = null; this.single = false; this.operation = 'select'; }
  select(columns = '*') { this.columns = columns; return this; }
  eq(field, value) { this.filters.push([field, value]); return this; }
  order(field, { ascending = true } = {}) { this.sort = [field, ascending]; return this; }
  maybeSingle() { this.single = true; return this; }
  insert(payload) { this.operation = 'insert'; this.payload = payload; return this; }
  delete() { this.operation = 'delete'; return this; }
  async execute() {
    if (this.operation === 'insert') {
      const row = { ...this.payload };
      if (this.table === 'invoices' && !row.created_at) row.created_at = new Date().toISOString();
      const created = await addDoc(collection(this.db, this.table), row);
      return { id: created.id, ...row };
    }
    if (this.table === 'profiles' && this.filters.length === 1 && this.filters[0][0] === 'id') {
      const [id] = this.filters[0].slice(1), snapshot = await getDoc(doc(this.db, 'profiles', id));
      return snapshot.exists() ? { id: snapshot.id, ...normalized(snapshot.data()) } : null;
    }
    let source = collection(this.db, this.table);
    for (const [field, value] of this.filters) source = query(source, where(field, '==', value));
    if (this.sort) source = query(source, orderBy(this.sort[0], this.sort[1] ? 'asc' : 'desc'));
    const snapshot = await getDocs(source);
    let rows = snapshot.docs.map(item => ({ id: item.id, ...normalized(item.data()) }));
    if (this.operation === 'delete') {
      if (this.table !== 'invoices') throw new Error('Deleting this record type is not supported.');
      const remove = httpsCallable(this.functions, 'adminDeleteInvoice');
      for (const row of rows) await remove({ id: row.id });
      return null;
    }
    if (this.table === 'comments' && this.columns?.includes('profiles(display_name)')) {
      rows = await Promise.all(rows.map(async row => {
        const profile = await getDoc(doc(this.db, 'profiles', row.author_id));
        return { ...row, profiles: profile.exists() ? { display_name: profile.data().display_name } : null };
      }));
    }
    return this.single ? rows[0] || null : rows;
  }
  then(resolve, reject) { return wrap(() => this.execute()).then(resolve, reject); }
}

class RealtimeAdapter {
  constructor(db) { this.db = db; }
  on(_event, filter, callback) { this.collection = filter?.table || 'invoices'; this.callback = callback; return this; }
  subscribe() { this.stop = onSnapshot(collection(this.db, this.collection), () => this.callback?.()); return this; }
  unsubscribe() { this.stop?.(); }
}
