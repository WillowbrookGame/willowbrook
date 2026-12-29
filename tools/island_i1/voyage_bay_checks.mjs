import assert from 'node:assert/strict';
import {Bay,field,boostSpeed} from './voyage_bay.mjs';
import {loadSea} from './helm_world.mjs';
const sea=loadSea(process.argv[2]);
const clamp=v=>Math.max(-1,Math.min(1,v));
const wrap=v=>Math.atan2(Math.sin(v),Math.cos(v));

for(const sign of [1,-1])for(const pair of [false,true]){
  const w=new Bay(sea), pilot=w.join(), kid=w.join(), eye=w.join();
  function ready(p,clear=true){w.command(p,{op:'ready',clear})}
  ready(kid);
  w.command(kid,{op:'pilot',airMail:3});
  assert.equal(w.pilot,null);
  ready(pilot);
  w.command(pilot,{op:'pilot'});
  w.command(kid,{op:'ride'});
  assert.equal(w.rider,null);
  if(pair){
    w.command(pilot,{op:'invite'});
    w.command(kid,{op:'ride'});
    w.command(eye,{op:'ride'});
    assert.equal(w.rider,kid);
    ready(kid,false);
    w.command(pilot,{op:'launch'});
    assert.equal(w.phase,'parked');
    ready(kid);
  }
  w.command(pilot,{op:'launch'});
  assert.equal(w.phase,'roll');
  const a=100*sign;
  const path=[[-27+a,-195],[-27+a,62],[-5,180],[-27-a,94],[-27-a,-204],[-27,-258],[-27,-158]];
  let i=0, landed=false, peak=0;
  while(w.tick<6000 && w.phase!=='parked'){
    ready(pilot);ready(kid);
    if(w.phase==='fly'){
      const b=w.plane;
      if(i<6 && Math.hypot(path[i][0]-b.x,path[i][1]-b.z)<19)i++;
      const aim=Math.atan2(b.x-path[i][0],b.z-path[i][1]);
      const turn=clamp(wrap(aim-b.yaw)*2.8);
      w.command(pilot,{op:'input',turn,climb:i===6?-1:0,boost:true});
      w.command(kid,{op:'input',turn:99,boost:false});
      assert.equal(w.input.turn,turn);
      if(i===6 && w.linedUp()){
        ready(pair?kid:pilot,false);
        w.command(pilot,{op:'land'});
        assert.equal(w.phase,'fly');
        ready(pair?kid:pilot);
        w.command(pilot,{op:'land'});
        assert.equal(w.phase,'final');
        landed=true;
      }
    }
    w.advance();
    peak=Math.max(peak,w.plane.speed);
    assert.deepEqual(w.view(eye).plane,w.view(pilot).plane);
    if(w.phase==='final'&&w.plane.y<1){
      assert(Math.abs(w.plane.x-field.x)<1 && Math.abs(w.plane.z-field.z)<44);
    }
  }
  assert(landed && w.phase==='parked' && !w.pilot && !w.rider);
  assert.equal(kid.profile.airMail,0);
  assert.equal(pilot.profile.airMail,3);
  assert(peak>22 && peak<=boostSpeed);
  console.log('PASS loop',sign,pair?'with passenger':'solo',w.tick,'ticks');
}
const w=new Bay(sea), p=w.join(), q=w.join();
for(const actor of [p,q])w.command(actor,{op:'ready',clear:true});
for(const op of ['pilot','invite','ride','launch'])w.command(op==='ride'?q:p,{op});
for(let i=0;i<270;i++)w.advance();
assert.equal(w.phase,'fly');
for(let i=0;i<1500;i++){
  w.command(p,{op:'input',climb:-1,boost:true});
  w.advance();
  assert(w.plane.z>-390);
}
Object.assign(w.plane,{x:sea.chart.snow[0],z:sea.chart.snow[1]-580,y:30,yaw:Math.PI,speed:boostSpeed});
let closest=Infinity;
for(let i=0;i<2000;i++){
  w.command(p,{op:'input',climb:-1,boost:true});
  w.advance();
  const d=Math.abs(w.plane.z-sea.chart.snow[1]);
  closest=Math.min(closest,d);
  if(d<300)assert(w.plane.y>96);
}
assert(closest<.5);
w.leave(p);
assert(!w.rider && !w.pilot && w.phase==='parked');
assert.equal(w.join(p.key).profile.airMail,3);
console.log('PASS boost clearance, turnback, pilot loss and license retention');
