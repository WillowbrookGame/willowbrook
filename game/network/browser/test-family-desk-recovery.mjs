import assert from 'node:assert/strict';
import {fork,spawnSync} from 'node:child_process';
import {once} from 'node:events';
import {mkdtemp,readFile,readdir,rm,writeFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {startLocalServer} from './server.mjs';
import {deskLockName} from './family_desk_preview.mjs';
import {makeStore} from './standalone-runtime/world-store.mjs';

const options=dir=>({accountsDir:dir,parentDeskFile:join(dir,'.willowbrook-family-desk-opt-in'),port:0});
if(process.send&&process.argv[2]==='--writer'){
 const server=await startLocalServer(options(process.argv[3]));
 process.once('disconnect',()=>server.close());
 process.send('ready');
}else{
 const dir=await mkdtemp(join(tmpdir(),'willowbrook-family-desk-recovery-'));
 const file=join(dir,'preview-accounts-v1.json'),marker=options(dir).parentDeskFile;
 const open=()=>startLocalServer(options(dir));
 const setup=()=>spawnSync(process.execPath,[fileURLToPath(new URL('./parent_desk_setup.mjs',import.meta.url)),
  '--accounts-dir',dir,'--parent-desk-file',marker,'--owner','recovery_owner'],
  {input:'Disposable owner fixture only\n',timeout:10000,windowsHide:true});
 const snapshot=async()=>{
  const result={};
  for(const name of await readdir(dir,{recursive:true})){
   if(name!=='backups'&&name!==deskLockName)result[name]=await readFile(join(dir,name));
  }
  return result;
 };
 let child,server;
 try{
  await writeFile(marker,'willowbrook-local-family-desk-v1\n');
  // Start with an older save directory which has no reservation file yet.
  await writeFile(join(dir,'.willowbrook-preview-store'),'willowbrook-godot-local-account-preview-v1\n');
  const data=makeStore(null).state;
  const good=JSON.stringify(data);
  await writeFile(file+'.bak',good);
  await writeFile(file+'.tmp','uncommitted primary');
  await writeFile(file+'.bak.tmp','interrupted copy');
  for(const [invalid,reason] of [
   [{familyDesk:{version:1}},/family desk data/i],
   [{familyChatPolicy:{version:1,enabled:'yes'}},/family chat policy/i]
  ]){
   await writeFile(file,JSON.stringify({...data,...invalid}));
   const before=await snapshot();
   await assert.rejects(open(),reason);
   await assert.rejects(startLocalServer({...options(dir),seedAccounts:[{username:'fixture',password:'disposable'}]}),reason);
   assert.equal(setup().status,1);
   assert.deepEqual(await snapshot(),before);
   assert.ok(!(await readdir(dir)).includes(deskLockName));
  }
  console.log('PASS rejected Family Desk data and chat policy leave primary, backup and both staging files intact');

  await writeFile(file,good);
  const legacy=join(dir,'.willowbrook-family-desk-writer');
  await writeFile(legacy,'x'.repeat(32));
  await assert.rejects(open(),/legacy.*lock/i);
  assert.equal(await readFile(legacy,'utf8'),'x'.repeat(32));
  await rm(legacy);
  assert.equal(setup().status,0);
  // Later startups take the reservation before reading. A validation failure
  // must release it and keep even a known-good, older backup recoverable.
  const valid=await readFile(file);
  const broken=JSON.parse(valid);
  broken.familyDesk.owner.digest='damaged';
  await writeFile(file,JSON.stringify(broken));
  await writeFile(file+'.bak',valid);
  await writeFile(file+'.bak.tmp','preserve on validation failure');
  const damaged=await snapshot();
  await assert.rejects(open(),/invalid family owner/i);
  assert.deepEqual(await snapshot(),damaged);
  await writeFile(file,valid);
  child=fork(fileURLToPath(import.meta.url),['--writer',dir],{windowsHide:true});
  const exited=once(child,'exit');
  const [message]=await once(child,'message',{signal:AbortSignal.timeout(15000)});
  assert.equal(message,'ready');
  const committed=await readFile(file);
  await writeFile(file+'.tmp','partial write');
  await writeFile(file+'.bak.tmp','partial backup');
  const held=await snapshot();
  await assert.rejects(open(),/already locked/i);
  await assert.rejects(startLocalServer({port:0,accountsDir:dir}).then(other=>other.close()),/already locked/i);
  assert.equal(setup().status,1);
  assert.deepEqual(await snapshot(),held);
  child.kill('SIGKILL');
  await exited;
  child=null;
  server=await open();
  assert.equal(JSON.parse(await readFile(file)).familyDesk.owner.username,'recovery_owner');
  assert.deepEqual(await readFile(file+'.bak'),committed);
  assert.ok(!(await readdir(dir)).some(n=>n.endsWith('.tmp')));
  await assert.rejects(open(),/already locked/i);
  await server.close();
  server=await open();
  console.log('PASS active writer excludes server and setup, forced process death releases ownership, normal restart works');
 }finally{
  if(child&&child.exitCode===null&&child.signalCode===null){
   const exited=once(child,'exit');
   child.kill('SIGKILL');
   await exited;
  }
  await server?.close();
  await rm(dir,{recursive:true,force:true});
 }
}
