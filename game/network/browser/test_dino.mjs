import assert from 'node:assert/strict';
import {Field,DIG,TOW} from './dino_field.mjs';
import {Drive,prizes} from './dino_run.mjs';
import {createDino,settle} from './dino.mjs';
import {makeStore} from './standalone-runtime/world-store.mjs';
import {mkdtempSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';

function steer(r){
  const row=r.rows[r.index],d=row.at-r.s,k=row.kind;
  let goal=row.lane;
  if(['rock','herd','meteor','branch'].includes(k)){
    const time=r.tick+1+Math.floor((d-272)/Math.max(65,r.v));
    const x=['rock','herd'].includes(k)?490-Math.abs((time*(k==='herd'?14:9)+r.roll(r.index))%1960-980):goal;
    goal=x<0?535:-535;
  }
  if(k==='fork')goal=r.hp>=3?-430:430;
  const err=goal-r.x-Math.trunc(r.dx*17/10);
  let cmd=Math.abs(err)<30?0:err<0?1:2;
  if(['photo','cache','gate','mud','raptor','nest'].includes(k)&&r.tick>=r.retryAt[0]&&d<Math.max(1000,1580-r.hard*50)&&(Math.abs(r.x-row.lane)<224||k==='raptor'))cmd|=8;
  if(!r.spotted&&d<=2900&&d>=1900)cmd|=16;
  return cmd;
}
// One passenger is early, then a teammate lands the close-range shot.
const pair=new Drive(0,0,21,2);
Object.assign(pair,{tick:20,s:2340,v:65});
pair.step([8,0]);
assert.equal(pair.points,0);
pair.s=3250;
pair.step([0,8]);
assert.equal(pair.points,1);
assert.equal(pair.amber,11);
assert.deepEqual(pair.credit,[0,1,0,0]);
const checks=[];
for(let level=0;level<=12;level++){
  const r=new Drive(level,level>6?3:level%3,98401+level*17);
  let sum=0;
  while(!r.done&&r.tick<3000){
    r.step([steer(r)]);
    sum=(sum*31+r.x+7*r.s+13*r.hp+17*r.points+19*r.amber+23*r.shots+31*r.credit[0]+43*r.eggs)%2147483647;
  }
  assert.ok(r.win&&r.eggs);
  checks.push(sum);
}
assert.deepEqual(checks,[1170433032,2140925099,1299971617,39741250,821269801,205331293,1608066607,2076698949,316856728,941095096,1878022827,327602188,572006840]);
function towControls(r){
  const side=[100,-100,-100,-100,80,-100,-80][r.tier];
  const change=[110,115,70,145,-200,148,-120][r.tier];
  const slider=101+(r.z<change?r.originSide*side:0);
  return [slider<<5,r.tick%46>=38?16:8];
}
const recoveries=[];
for(let level=0;level<7;level++){
  const r=new Field(level,TOW,131+level*37,2);
  let sum=0;
  while(!r.done&&r.tick<1500){
    r.step(towControls(r));
    sum=(sum*31+10000+r.x+7*r.z+13*r.hp+17*r.points+19*r.amber+23*r.strain+31*r.credit[0]+43*r.force)%2147483647;
  }
  assert.ok(r.win&&r.points===2);
  recoveries.push(sum);
}
assert.deepEqual(recoveries,[1199200936,1986002291,641066300,1713422317,1889426183,211090896,953724272]);
const temp=mkdtempSync(join(tmpdir(),'dino-test-'));
try{
  const file=join(temp,'accounts.json'),store=makeStore(file);
  const players=['dino_test_a','dino_test_b','dino_test_c'].map(username=>{
    store.createApprovedAccount(username,'test expedition fixture');
    return {profile:store.state.profiles[username],zone:'dino',ws:{}};
  });
  const [a,b,c]=players;
  const host=createDino({store,send:(ws,v)=>ws.last=v,present:p=>p.online!==false,describe:p=>({alias:p.profile.username,character:'male-a'})});
  const cmd=(p,action,code=0)=>host.handle(p,{action,cmd:code,stars:9999,level:6,cleared:127,gain:9999});
  cmd(a,'solo',6);assert.equal(a.ws.last.action,'locked');
  cmd(a,'solo',30);assert.equal(a.ws.last.action,'locked');
  cmd(a,'care',0);assert.equal(a.ws.last.ok,false);
  cmd(a,'join');cmd(b,'join');cmd(c,'join');cmd(b,'start');
  assert.equal(a.ws.last.action,'lobby');
  cmd(a,'leave');assert.equal(b.ws.last.slot,0);cmd(b,'start');
  function drive(p){
    const packet=p.ws.last;
    assert.equal(packet.action,'start');
    const r=new Drive(packet.level,packet.mode,packet.seed,packet.people.length);
    r.hp=packet.hp;
    while(!r.done&&r.tick<3000){
      const input=steer(r);
      cmd(p,'drive',input);
      host.tick();
      r.step([input,0,0,0]);
    }
    assert.equal(p.ws.last.action,'result');
    assert.ok(r.win&&p.ws.last.gain);
    return p.ws.last;
  }
  const before=b.profile.stars;
  const first=drive(b);
  assert.ok(first.earned>=2&&first.cargo>0);
  assert.equal(c.ws.last.gain,0);
  assert.equal(c.ws.last.book.cleared,0);
  cmd(b,'push');
  assert.equal(b.ws.last.level,1);
  const second=drive(b);
  assert.equal(second.book.cleared,3);
  assert.ok(second.gain>first.gain);
  assert.equal(second.cargo,first.cargo+Math.floor(second.gain/2));
  const save=store.save;
  store.save=()=>{throw Error('disk full');};
  cmd(b,'bank');assert.equal(b.ws.last.ok,false);
  assert.equal(b.profile.dino.amber,second.book.amber);
  store.save=save;cmd(b,'bank');cmd(b,'bank');
  assert.equal(b.profile.dino.amber,first.gain+second.gain);
  const egg=Math.log2(first.book.eggs);
  for(const n of [2,1]){cmd(b,'care',n*16+egg);assert.equal(b.ws.last.ok,false);}
  for(const n of [0,1,2]){cmd(b,'care',n*16+egg);assert.equal(b.ws.last.ok,true);}
  const disk=makeStore(file).state.profiles[b.profile.username];
  assert.equal(disk.dino.released,first.book.eggs);
  assert.equal(disk.stars,before+first.earned+second.earned);
  cmd(b,'solo');cmd(b,'pause',1);host.tick();assert.equal(b.ws.last.action,'start');
  b.online=false;host.tick();b.online=true;cmd(b,'solo');
  assert.equal(b.ws.last.action,'start');cmd(b,'leave');
  // A drag followed by lift between frames still moves the drum.
  cmd(a,'solo',TOW*8);
  cmd(a,'drive',201<<5);cmd(a,'drive',1<<5);cmd(a,'drive',0);
  host.tick();
  assert.deepEqual(a.ws.last.inputs,[1<<5]);
  // A head-on wedge immediately forfeits the rescue, even with full health.
  cmd(a,'drive',4);
  host.tick();
  cmd(a,'drive',8);
  for(let i=0;i<60&&a.ws.last.action!=='result';i++)host.tick();
  const loss=a.ws.last;
  assert.equal(loss.action,'result');
  assert.equal(loss.gain,0);
  assert.equal(loss.earned,0);
  assert.equal(loss.book.tows,0);
  cmd(a,'push');
  assert.equal(a.ws.last,loss);
  // Start both jobs on profiles that have never driven. The driver and
  // helper share the physical task, but only participants get rewards.
  const crew=[a,c];
  for(const mode of [DIG,TOW]){
    const key=mode===DIG?'bones':'tows';
    cmd(a,'solo',mode*8+1);
    assert.equal(a.ws.last.action,'locked');
    for(const member of crew)cmd(member,'join',mode*8);
    cmd(a,'start');
    for(let level=0;level<7;level++){
      const packet=a.ws.last;
      assert.equal(packet.level,level);
      assert.equal(packet.mode,mode);
      const task=new Field(level,mode,packet.seed,2);
      task.hp=packet.hp;
      const tick=inputs=>{
        for(let i=0;i<2;i++)cmd(crew[i],mode===DIG?'pick':'drive',inputs[i]);
        host.tick();task.step(inputs);
      };
      if(mode===DIG){
        let seat=0;
        for(const j of task.marks)tick(seat++%2?[j+33,0]:[0,j+33]);
        assert.ok(task.soil.every(n=>n===1));
        for(let j=0;j<task.goal;j++)tick(j%2?[j+1,0]:[0,j+1]);
      }else{
        while(!task.done&&task.tick<1500){
          tick(towControls(task));
        }
      }
      assert.equal(task.win,true);
      for(const member of crew){
        const result=member.ws.last;
        assert.equal(result.action,'result');
        assert.equal(result.earned,prizes[level]);
        assert.equal(result.book.cleared,0);
        assert.equal(result.book[key],(2<<level)-1);
        assert.ok(result.gain>0);
      }
      for(const member of crew)cmd(member,level<6?'push':'bank');
    }
    assert.equal(makeStore(file).state.profiles[a.profile.username].dino[key],127);
  }
  // After a successful replay only the banked half survives a wedge
  // on the next site. Neither a late bank nor a push can revive the tow.
  const balance=a.profile.stars;
  cmd(a,'solo',TOW*8);
  const replay=new Field(0,TOW,a.ws.last.seed);
  while(!replay.done&&replay.tick<1500){
    const [angle,drum]=towControls(replay);
    cmd(a,'drive',angle|drum);
    host.tick();
    replay.step([angle|drum]);
  }
  const safe=a.ws.last.book.amber;
  assert.ok(replay.win&&a.ws.last.cargo>0);
  cmd(a,'push');
  assert.equal(a.ws.last.level,1);
  cmd(a,'drive',8);
  for(let i=0;i<60&&a.ws.last.action!=='result';i++)host.tick();
  assert.equal(a.ws.last.action,'result');
  assert.equal(a.ws.last.gain,0);
  cmd(a,'bank');
  cmd(a,'push');
  assert.equal(a.ws.last.action,'result');
  assert.equal(a.profile.dino.amber,safe);
  assert.equal(a.profile.stars,balance);
  cmd(a,'solo',TOW*8+1);
  assert.equal(a.ws.last.depth,0);
  assert.equal(a.ws.last.hp,4);
  cmd(a,'leave');
  const p={stars:0};
  for(let l=0;l<7;l++){
    const r=new Drive(l,0,41000+l);
    Object.assign(r,{shots:3,saves:4,credit:[2],done:true,win:true});
    const one=settle({save(){}},p,r,0,l,22000);
    assert.equal(one.earned,prizes[l]+(l===0?7:0));
    assert.equal(settle({save(){}},p,r,0,0,22000).earned,0);
    if(l===6)assert.equal(settle({save(){}},p,r,0,0,22007).earned,7);
  }
  assert.equal(p.stars,81);
  const sparse=Object.assign(new Drive(6,3,3),{done:true,win:true,credit:[2]});
  assert.equal(settle({save(){}},p,sparse,0,5,22007,900).gain,905);
  console.log('PASS Dino Island digs, recoveries, replay, crew leadership, idle seats, risk, bank rollback, care, rewards and reload');
}finally{rmSync(temp,{recursive:true,force:true});}
