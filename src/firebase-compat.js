import { initializeApp, getApps } from 'firebase/app';
import { getAuth, signInWithEmailAndPassword, signOut, onAuthStateChanged } from 'firebase/auth';
import { getFirestore, collection, doc, getDoc, getDocs, addDoc, deleteDoc, query, where, orderBy, onSnapshot } from 'firebase/firestore';
import { getStorage, ref, uploadBytes, getDownloadURL } from 'firebase/storage';
import { getFunctions, httpsCallable } from 'firebase/functions';

const result = (data = null, error = null) => ({ data, error });
const normalize = value => value?.toDate ? value.toDate().toISOString() : value;
const normalized = data => Object.fromEntries(Object.entries(data || {}).map(([k,v]) => [k, normalize(v)]));
const wrap = async fn => { try { return result(await fn()); } catch (error) { return result(null, error); } };

export function createClient(config) {
  const app = getApps().length ? getApps()[0] : initializeApp(config);
  const auth = getAuth(app), firestore = getFirestore(app), storage = getStorage(app), functions = getFunctions(app);
  const api = {
    auth: {
      signInWithPassword: async ({email,password}) => wrap(async () => ({user:(await signInWithEmailAndPassword(auth,email,password)).user})),
      signOut: async () => wrap(() => signOut(auth)),
      onAuthStateChange: callback => ({ data: { subscription: { unsubscribe: onAuthStateChanged(auth, user => callback('SIGNED_IN', user ? {user} : null)) } } }),
      getSession: async () => result(auth.currentUser ? {session:{user:auth.currentUser}} : {session:null})
    },
    from: table => new QueryAdapter(firestore, table),
    rpc: async (name, args) => wrap(async () => (await httpsCallable(functions, name)(args)).data),
    storage: { from: bucket => ({
      upload: async (path,file,options={}) => wrap(async () => { const uploaded=await uploadBytes(ref(storage,`${bucket}/${path}`),file,{contentType:options.contentType}); return {path:uploaded.ref.fullPath}; }),
      createSignedUrl: async path => wrap(async () => ({signedUrl:await getDownloadURL(ref(storage,`${bucket}/${path}`))}) )
    }) },
    channel: () => new RealtimeAdapter(firestore),
    removeChannel: channel => channel?.unsubscribe?.()
  };
  return api;
}

class QueryAdapter {
  constructor(db, table) { this.db=db; this.table=table; this.filters=[]; this.sort=null; this.single=false; this.operation='select'; this.payload=null; }
  select(columns='*') { this.columns=columns; return this; }
  eq(field,value) { this.filters.push([field,value]); return this; }
  order(field,{ascending=true}={}) { this.sort=[field,ascending]; return this; }
  maybeSingle() { this.single=true; return this; }
  insert(payload) { this.operation='insert'; this.payload=payload; return this; }
  delete() { this.operation='delete'; return this; }
  async execute() {
    if(this.operation==='insert') {
      const row={...this.payload};
      if(this.table==='invoices') row.created_at=new Date().toISOString();
      const refDoc=await addDoc(collection(this.db,this.table),row);
      return {id:refDoc.id,...row};
    }
    let q=collection(this.db,this.table);
    for(const [field,value] of this.filters) q=query(q,where(field,'==',value));
    if(this.sort) q=query(q,orderBy(this.sort[0],this.sort[1]?'asc':'desc'));
    const snap=await getDocs(q);
    let rows=snap.docs.map(d=>({id:d.id,...normalized(d.data())}));
    if(this.operation==='delete') { for(const row of rows) await deleteDoc(doc(this.db,this.table,row.id)); return null; }
    if(this.table==='comments' && this.columns?.includes('profiles(display_name)')) {
      rows=await Promise.all(rows.map(async row=>{const p=await getDoc(doc(this.db,'profiles',row.author_id));return {...row,profiles:p.exists()?{display_name:p.data().display_name}:null};}));
    }
    if(this.single) return rows[0]||null;
    return rows;
  }
  then(resolve,reject) { return wrap(()=>this.execute()).then(resolve,reject); }
}

class RealtimeAdapter {
  constructor(db) { this.db=db; }
  on(_event, filter, callback) { this.collection=filter?.table||'invoices';this.callback=callback;return this; }
  subscribe() { this.stop=onSnapshot(collection(this.db,this.collection),()=>this.callback?.());return this; }
  unsubscribe() { this.stop?.(); }
}
