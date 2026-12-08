const ts=require('typescript');
const fs=require('fs'),Module=require('module');
const src=fs.readFileSync(__dirname+'/../../src/secureStorage.ts','utf8');
const js=ts.transpileModule(src,{compilerOptions:{module:'commonjs',target:'es2019',esModuleInterop:true}}).outputText;
// mocks
const store=new Map();
const real={getItem:async k=>store.has(k)?store.get(k):null,setItem:async(k,v)=>{store.set(k,v)},removeItem:async k=>{store.delete(k)},
 multiGet:async ks=>ks.map(k=>[k,store.has(k)?store.get(k):null]),multiSet:async ps=>{ps.forEach(([k,v])=>store.set(k,v))},multiRemove:async ks=>ks.forEach(k=>store.delete(k)),
 getAllKeys:async()=>[...store.keys()],clear:async()=>store.clear()};
let nativeOn=true, failSeal=new Set();
const crypto=require('crypto');
const KEY=crypto.randomBytes(32);
const native={sealLocal:p=>{ if(!nativeOn||failSeal.has(p)) return ''; const iv=crypto.randomBytes(12);const c=crypto.createCipheriv('aes-256-gcm',KEY,iv);const ct=Buffer.concat([c.update(p,'utf8'),c.final(),c.getAuthTag()]);return 'bsr1:'+Buffer.concat([iv,ct]).toString('base64')},
 openLocal:b=>{try{const raw=Buffer.from(b.slice(5),'base64');const d=crypto.createDecipheriv('aes-256-gcm',KEY,raw.subarray(0,12));d.setAuthTag(raw.subarray(raw.length-16));return 'ok:'+Buffer.concat([d.update(raw.subarray(12,raw.length-16)),d.final()]).toString('utf8')}catch{return ''}}};
const m={exports:{}};
const req=n=>n==='@react-native-async-storage/async-storage'?{__esModule:true,default:real}:n==='./native'?native:require(n);
new Function('require','module','exports',js)(req,m,m.exports);
const S=m.exports.default, migrate=m.exports.migrateLocalData;
let ok=true; const t=(n,c)=>{console.log((c?'PASS ':'FAIL ')+n); if(!c) ok=false};
(async()=>{
 // legacy install: plain data incl. unicode and a long JSON
 const legacy={'wird-v1':JSON.stringify({streak:7,best:12,days:{'2026-12-08':10}}),'settings-v4':JSON.stringify({city:'القاهرة'}),'x':''};
 for(const[k,v]of Object.entries(legacy)) store.set(k,v);
 t('plain values read before migration', (await S.getItem('wird-v1'))===legacy['wird-v1']);
 const r=await migrate();
 t('migrated all 3 plain values: '+JSON.stringify(r), r.migrated===3&&r.failed===0);
 t('stored form is ciphertext, no readable text', [...store.entries()].filter(([k])=>k!=='enc-status-v1').every(([k,v])=>v.startsWith('bsr1:')&&!v.includes('streak')&&!v.includes('القاهرة')));
 t('values read back identical (streak/ward intact)', (await S.getItem('wird-v1'))===legacy['wird-v1'] && (await S.getItem('settings-v4'))===legacy['settings-v4'] && (await S.getItem('x'))==='');
 t('multiGet decrypts', (await S.multiGet(['wird-v1','nope']))[0][1]===legacy['wird-v1'] && (await S.multiGet(['nope']))[0][1]===null);
 await S.setItem('new','hello'); t('new write is sealed', store.get('new').startsWith('bsr1:') && (await S.getItem('new'))==='hello');
 await S.multiSet([['a','1'],['b','2']]); t('multiSet sealed', store.get('a').startsWith('bsr1:') && (await S.getItem('b'))==='2');
 const r2=await migrate(); t('second pass is a no-op', r2.migrated===0&&r2.failed===0);
 // failure: one value cannot be sealed -> stays plain and readable, others migrate
 store.set('bad','cannot-seal'); store.set('good','fine'); failSeal.add('cannot-seal');
 const r3=await migrate(); t('failed value reported and left readable: '+JSON.stringify(r3), r3.failed===1&&r3.migrated===1&&store.get('bad')==='cannot-seal'&&(await S.getItem('bad'))==='cannot-seal');
 // native missing entirely: writes stay plain, nothing lost
 nativeOn=false; await S.setItem('p','plain-ok'); t('no native: write falls back to plain, readable', store.get('p')==='plain-ok'&&(await S.getItem('p'))==='plain-ok');
 nativeOn=true;
 // race: app writes a key while migration is mid-pass
 store.set('race','old'); const orig=real.getItem; let hit=false;
 real.getItem=async k=>{const v=await orig(k); if(k==='race'&&!hit){hit=true; await S.setItem('race','new');} return v;};
 await migrate(); real.getItem=orig; t('a write during migration is not overwritten by the old value', (await S.getItem('race'))==='new');
 // lost key: ciphertext that cannot be opened -> null, no throw
 store.set('lost','bsr1:AAAA'); t('unopenable ciphertext reads as null, no crash', (await S.getItem('lost'))===null);
 console.log(ok?'ALL PASS':'SOME FAILED'); process.exit(ok?0:1);
})();
