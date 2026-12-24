// SPDX-License-Identifier: MIT
import assert from 'node:assert/strict';
import {readFile,stat,chmod} from 'node:fs/promises';
import {join} from 'node:path';
import {setTimeout as wait} from 'node:timers/promises';
import {pathToFileURL} from 'node:url';
import {digest} from './releases.mjs';

export async function packagedWorker(root,revision){
 const dir=join(root,'paintball-runtime'),project=join(dir,'project');
 const exe=join(dir,'godot-paintball-stdio'),engine=join(dir,'Godot_v4.7.2-stable_linux.x86_64');
 assert(process.platform==='linux'&&process.arch==='x64','Online VPS Paintball requires Linux x64');
 assert.equal((await readFile(join(project,'BUILD-REVISION'),'utf8')).trim(),revision,'Wrong Paintball revision');
 assert.equal(await digest(engine),'8d106cbe6144c2dc7e881d61d2429c1a8a76e6b22ef48bd5e48dcf934953f71e','Wrong Godot binary');
 assert.equal(await digest(exe),await digest(join(root,'deploy/godot-paintball-stdio')));
 for(const name of ['project.godot','game/network/paintball/match_worker.gd','game/network/paintball/match_authority.gd']){
  assert.equal(await digest(join(project,name)),await digest(join(root,name)),'Mismatched Paintball project');
 }
 assert((await stat(join(project,'.godot/global_script_class_cache.cfg'))).size>0);
 assert((await stat(join(project,'.godot/imported'))).isDirectory());
 await chmod(engine,0o700);await chmod(exe,0o700);
 return {exe,project};
}

// Exercise the actual supervised pipe. No public lobby, real accounts or rewards.
// The release gate waits for the full round clock. On boot check through landing.
export async function checkRounds(worker,finish=false){
 for(let i=0;i<90&&!worker?.healthy();i++)await wait(100);
 assert(worker?.healthy(),'Paintball did not handshake');
 const rooms=[];
 try{
  for(const count of [2,4]){
   const room='check_'+count;
   const humans=Array.from({length:count},(_,i)=>({slot:String(i),alias:'Player '+i}));
   async function call(op,slot='0',extra={}){
    const result=await worker.call(op,{room,slot,...extra});
    assert(result?.ok,'Paintball '+op+' failed');
    return result.view;
   }
   await call('open','0',{humans});
   rooms.push({room,call,humans});
   for(const {slot} of humans)await call('ready',slot);
  }
  for(const {call,humans} of rooms){
   async function until(test,ms,label){
    const limit=Date.now()+ms;
    do{
     const view=await call('view');
     const players=humans.map(h=>view.players.find(p=>!p.bot&&p.slot===h.slot));
     if(players.every(p=>p?.connected)&&test(view,players))return;
     await wait(60);
    }while(Date.now()<limit);
    throw Error('Paintball '+humans.length+' players failed '+label);
   }
   const floor=p=>p.grounded&&Math.abs(p.position[1])<0.12;
   await until((v,ps)=>v.phase==='playing'&&!v.countdownMs&&ps.every(floor),8000,'spawn');
   await Promise.all(humans.map(({slot})=>call('input',slot,{frame:{
    sequence:1,x:0,z:0,yaw:0,pitch:0,jump:true,paint:false
   }})));
   await until((v,ps)=>ps.every(p=>!p.grounded&&p.position[1]>0.35),1800,'jump');
   await until((v,ps)=>ps.every(floor),3000,'landing');
  }
  if(finish)for(const {call,humans} of rooms){
   const limit=Date.now()+90000;
   for(;;){
    const v=await call('view');
    if(['between','finished'].includes(v.phase)){
     assert(humans.every(h=>v.ranking.some(r=>r.slot===h.slot&&!r.bot&&!r.left)));
     console.log('PASS packaged Paintball',humans.length,'players grounded, jumped, landed and ranked');
     break;
    }
    assert(v.phase==='playing'&&Date.now()<limit,'Paintball round did not finish');
    await wait(500);
   }
  }
 }finally{
  for(const {call} of rooms)await call('close');
 }
}

export async function qualify(root,revision){
 const config=await packagedWorker(root,revision);
 const {startPaintballWorker}=await import(pathToFileURL(join(root,'game/network/browser/paintball_worker_preview.mjs')));
 const worker=startPaintballWorker(config);
 try{await checkRounds(worker,true);}finally{worker.close();}
}
