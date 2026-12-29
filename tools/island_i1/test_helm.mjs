// Deterministic controller trials. Fixture poses are local to this test process.
// No teleport, clock or pose command is available on the socket.
import assert from 'node:assert/strict';
import {writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {Harbor,loadSea,dt} from './helm_world.mjs';
import {createPreviewFishing} from '../../game/network/browser/fishing_progress_preview.mjs';

const folder=process.argv[2], sea=loadSea(folder,process.argv.includes('--islands'));
const results={}, trace=['case,tick,x,z,yaw,speed,clearance,warning,blocked'];
const round=x=>Number(x.toFixed(4));
const wrap=a=>Math.atan2(Math.sin(a),Math.cos(a));
const drive=(h,throttle=0,steer=0,brake=false)=>{
  h.command(h.captain,{op:'input',throttle,steer,brake});
  h.advance();
};
function fixture(x,z,yaw,speed=0) {
  const h=new Harbor(sea);
  h.command(h.join(),{op:'board'});
  if (x!==undefined) Object.assign(h.boat,{x,z,yaw,speed});
  assert.equal(sea.blocked(h.boat),'');
  assert.ok(sea.edge(h.boat).gap>=0);
  return h;
}
function sample(name,h) {
  const b=h.boat,e=sea.edge(b);
  assert.ok(e.gap>=0);
  assert.equal(sea.blocked(b),'');
  if (h.tick%6===0) trace.push([name,h.tick,...[b.x,b.z,b.yaw,b.speed,e.gap].map(round),
    Number(e.warning),h.obstacle].join(','));
}
function record(name,data) {
  results[name]=data;
  console.log('PASS',name,JSON.stringify(data));
}

// Steer with discrete helm commands, aiming several metres ahead of the nearest sample.
for (const name of ['willowbrook_cw','willowbrook_ccw','snowbell_cw','snowbell_ccw',
                   'channel_reversal','eastern_detour','marina_reversal']) {
  const pts=sea.routes.paths[name], [x,z]=pts[0];
  const tight=name.endsWith('reversal');
  const h=fixture(x,z,Math.atan2(pts[1][0]-x,pts[1][1]-z)), b=h.boat;
  let i=0, warnings=0,minGap=Infinity,maxError=0,nearestFerry=Infinity;
  const d=([u,v])=>Math.hypot(u-b.x,v-b.z);
  while (i<pts.length-2 && h.tick<18000) {
    while (i<pts.length-1 && d(pts[i+1])<=d(pts[i])) i++;
    maxError=Math.max(maxError,d(pts[i]));
    const [u,v]=pts[Math.min(i+(tight?7:18),pts.length-1)];
    const error=wrap(Math.atan2(u-b.x,v-b.z)-b.yaw);
    drive(h,!tight||b.speed<7?1:0,Math.abs(error)<.009?0:Math.sign(error));
    assert.equal(h.obstacle,'',name+' '+JSON.stringify(b));
    const e=sea.edge(b);
    minGap=Math.min(minGap,e.gap);
    if (e.warning) warnings++;
    // Start a ferry on the straight leg. Both travel through the same channel.
    if (name==='willowbrook_cw') {
      const z=65.58+3.04*h.tick*dt;
      nearestFerry=Math.min(nearestFerry,Math.hypot(b.x+.35,b.z-z));
    }
    sample(name,h);
  }
  assert.ok(i>=pts.length-2 && maxError<2,name+' deviation '+maxError);
  if (name.startsWith('willowbrook') || name.startsWith('snowbell')) assert.equal(warnings,0);
  record(name,{seconds:round(h.tick*dt),maxPathError:round(maxError),minEdgeGap:round(minGap),
    warningTicks:warnings,...(nearestFerry<Infinity?{ferryCenterDistance:round(nearestFerry)}:{})});
}

// Run a fresh berth-to-open-water trip with two connected players.
{
  const h=fixture(), p=h.captain, guest=h.join();
  const cast=()=>h.command(guest,{op:'cast'});
  h.command(guest,{op:'board'});
  h.command(guest,{op:'tow'});
  h.command(guest,{op:'input',throttle:1,steer:1,brake:false});
  h.command(p,{op:'input',throttle:100,steer:1,brake:false,x:42});
  h.advance();
  assert.equal(h.captain,p);
  assert.equal(h.boat.z,151);
  cast();
  assert.equal(h.view(guest).cast,false);
  for (let i=0;i<246;i++) drive(h,-1);
  for (let i=0;i<30;i++) drive(h,0,0,true);
  cast();
  assert.equal(h.view(guest).cast,true);
  for (let i=0;i<121;i++) drive(h,0,1);
  for (let i=0;i<430;i++) { drive(h,1); sample('departure',h); }
  assert.ok(h.boat.z>230);
  h.command(p,{op:'dock'});
  assert.ok(!h.assist && h.captain===p);
  for (let i=0;i<110;i++) h.advance();
  assert.equal(h.boat.speed,0);
  const maxRange=h.boat.z-151;
  h.command(p,{op:'tow'});
  h.advance();
  assert.ok(!h.view(guest).cast && h.boat.z===151 && !h.captain);
  h.command(guest,{op:'board'});
  assert.equal(h.captain,guest);
  h.leave(guest);
  assert.ok(!h.captain && h.boat.z===151);
  record('shared_pier',{maxRange:round(maxRange),unauthorizedInputs:'ignored',tow:'home',disconnect:'released'});
}
for (const side of [-1,1]) {
  const name=side<0?'dock_west':'dock_east';
  const h=fixture(-48+side*19,169,-side*Math.PI/2,7),p=h.captain;
  do {drive(h,1);sample(name,h);} while (!h.near && h.tick<120);
  assert.ok(h.near);
  h.command(p,{op:'dock'});
  assert.ok(!h.assist);
  while (h.boat.speed>=2) drive(h,0,0,true);
  h.command(p,{op:'dock'});
  assert.ok(h.assist);
  const start=h.tick;
  while (h.captain && h.tick<900) {h.advance();sample(name,h);}
  assert.ok(!h.captain && h.boat.x===-48 && h.boat.z===151);
  record(name,{assistSeconds:round((h.tick-start)*dt)});
}
{
  const h=fixture(-48,163,Math.PI), p=h.join();
  p.profile.previewFishing={inventory:[{id:'0123456789abcdeffedcba98',type:'goldfish'}],catches:[],sales:[],discovered:['goldfish']};
  const prior=structuredClone(p.profile);
  const target={operation:'cast',requestId:'crossing1',x:47,z:-18};
  // The target itself is clear. The line to it crosses the moving hull.
  assert.ok(!sea.overlaps(h.boat,[-52,162,.25,.25]));
  assert.ok(!h.fishing.apply(p,target).ok);
  h.command(p,{op:'cast'});
  assert.ok(h.view(p).cast);
  for (let i=0;i<120;i++) drive(h,1);
  assert.ok(!h.view(p).cast);
  assert.deepEqual(p.profile,prior);
  const bump=fixture(-46,163,Math.PI);
  for (let i=0;i<120;i++) drive(bump,1);
  assert.equal(bump.obstacle,'pier');
  for (let i=0;i<90;i++) drive(bump,-1);
  assert.ok(bump.boat.z>163);
  record('fishing',{movingLine:'blocked',crossedLine:'returned',inventory:'preserved',pier:'blocked and reversed'});
}
{
  let now=0, serial=0, saves=0;
  const b={x:47,z:160,yaw:Math.PI};
  const game=createPreviewFishing({save(){saves++;}},{
    clock:()=>now,random:()=>0,id:()=>String(++serial).padStart(24,'0'),
    offshoreHull:p=>sea.overlaps(b,[-5-p.x,144-p.z,.25,.25])
  });
  const p={zone:'beach',grounded:true,x:-52,y:0,z:2,updated:now,profile:{stars:0},fishingEquipped:true};
  assert.ok(game.apply(p,{operation:'cast',x:-52,z:-3,requestId:'cast-0001'}).ok);
  const cast=game.visual(p).cast;
  now=cast.biteAt;
  p.updated=now;
  const reel=held=>game.apply(p,{operation:'reel',held,castId:cast.id,requestId:'reel-test-'+(++serial)});
  assert.ok(reel(true).ok);
  for (let i=0;i<550 && game.visual(p).cast;i++) {
    b.z-=.26;
    now+=50;
    p.updated=now;
    game.update(p,now);
    assert.ok(reel(cast.reel.tension<.56).ok);
  }
  assert.equal(saves,1);
  assert.equal(game.snapshot(p).inventory.length,1);
  record('hooked_fish',{saves,catchCount:1});
}
{
  const h=fixture(-25,280,Math.PI/2,14.5);
  let warn,slowed,turned,min=Infinity;
  for (let i=0;i<1900;i++) {
    const last=h.boat.x;
    drive(h,1);
    const gap=sea.edge(h.boat).gap;
    if (h.view(h.captain).warning) warn??=gap;
    if (h.boat.x-last<14.49*dt) slowed??=gap;
    if (Math.abs(h.boat.yaw-Math.PI/2)>.01) turned??=gap;
    min=Math.min(min,gap);
    sample('edge',h);
  }
  assert.ok(warn>29 && slowed>14 && slowed<=15 && turned<=2 && min>=0 && h.boat.x<270);
  for (const yaw of [Math.PI/2,0]) {
    const run=fixture(-60,71,yaw,14.5);
    for (let i=0;i<60;i++) drive(run,1);
    assert.ok(Math.abs(Math.hypot(run.boat.x+60,run.boat.z-71)-14.5)<.001);
  }
  record('edge',{warn:round(warn),slowed:round(slowed),turned:round(turned),min:round(min),parallelAndInwardSpeed:14.5});
}
{
  const [cx,cz,deg]=sea.chart.reef, a=deg*Math.PI/180;
  const x=cx-6.8*Math.cos(a)-22.4*Math.sin(a),z=cz-6.8*Math.sin(a)+22.4*Math.cos(a);
  const h=fixture(x,z-30,0,14.5),p=h.captain;
  let near=Infinity;
  for (let i=0;i<250;i++) {
    drive(h,1);
    sample('over_launch',h);
    near=Math.min(near,Math.hypot(x-h.boat.x,z-h.boat.z));
    assert.equal(h.captain,p);
    assert.equal(h.boat.speed,14.5);
  }
  assert.deepEqual(p.profile,{});
  assert.ok(near<.13);
  record('over_launch',{x,z,nearest:round(near),profileWrites:0});
}
writeFileSync(join(folder,'trials.json'),JSON.stringify(results,null,2));
writeFileSync(join(folder,'helm.csv'),trace.join('\n')+'\n');
