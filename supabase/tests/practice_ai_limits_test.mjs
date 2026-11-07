// Isolated PostgreSQL WASM check; never connects to the hosted database.
import {readFile} from 'node:fs/promises';
import {pathToFileURL} from 'node:url';
import {strict as assert} from 'node:assert';
const modulePath=process.env.PGLITE_MODULE;
if(!modulePath)throw new Error('Set PGLITE_MODULE to the installed PGlite module path.');
const {PGlite}=await import(pathToFileURL(modulePath));
const db=new PGlite();
try{
  await db.exec(`create role anon; create role authenticated; create role service_role bypassrls;
    create schema auth; create table auth.users(id uuid primary key);
    grant usage on schema auth,public to service_role;`);
  await db.exec(await readFile('supabase/migrations/20261029132022_practice_ai_daily_limits.sql','utf8'));
  const ids=Array.from({length:11},(_,i)=>`00000000-0000-4000-8000-${String(i+1).padStart(12,'0')}`);
  for(const id of ids)await db.query('insert into auth.users values($1)',[id]);
  await db.exec('set role service_role');
  await assert.rejects(()=>db.query('select public.reserve_practice_ai_call($1)',[ids[0]]),/permission denied for table users/);
  await db.exec('reset role');
  await db.exec(await readFile('supabase/migrations/20261029154620_practice_ai_quota_auth_permissions.sql','utf8'));
  assert.equal((await db.query("select has_table_privilege('service_role','auth.users','select') as allowed")).rows[0].allowed,false);
  for(const role of ['anon','authenticated']){
    await db.exec(`set role ${role}`);
    await assert.rejects(()=>db.query('select public.reserve_practice_ai_call($1)',[ids[0]]),/permission denied/);
    await assert.rejects(()=>db.query('select * from public.practice_ai_user_usage'),/permission denied/);
    await db.exec('reset role');
  }
  await db.exec('set role service_role');
  const reserve=async id=>(await db.query('select public.reserve_practice_ai_call($1) as ok',[id])).rows[0].ok;
  assert.equal(await reserve(null),false);
  assert.equal(await reserve('00000000-0000-4000-8000-999999999999'),false);
  const first=await Promise.all(Array.from({length:8},()=>reserve(ids[0])));
  assert.equal(first.filter(Boolean).length,5);
  for(const id of ids.slice(1,10))for(let i=0;i<5;i++)assert.equal(await reserve(id),true);
  assert.equal(await reserve(ids[10]),false);
  assert.equal((await db.query('select calls from public.practice_ai_global_usage')).rows[0].calls,50);
  await db.exec('reset role');
  await db.query('delete from auth.users where id=$1',[ids[0]]);
  assert.equal((await db.query('select count(*)::int as n from public.practice_ai_user_usage where user_id=$1',[ids[0]])).rows[0].n,0);
  assert.equal((await db.query('select calls from public.practice_ai_global_usage')).rows[0].calls,50);
  console.log('SQL passed: service-only permissions, missing users, per-user/global ceilings, queued reservations, account deletion keeps global ceiling.');
}finally{await db.close();}
