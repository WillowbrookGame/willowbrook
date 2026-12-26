import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createBalloonStars,landingStars} from './balloon_stars.mjs';

const read=name=>JSON.parse(readFileSync(new URL('../../balloon_climb/'+name,import.meta.url),'utf8'));
const decks=read('star_decks.json');
const {gates}=read('star_rules.json');
const climb='balloon_climb';
const start={zone:climb,x:0,y:0,z:0,grounded:true};
const summit={...start,y:900,z:-3185};
const launch={zone:'town',x:0,y:900,z:30,grounded:false,dive:'fall'};
let now=0,saves=0,fail=false;
const host=createBalloonStars({save(){if(fail)throw Error('Test storage failure');saves++;}});
const player=()=>({zone:'private',profile:{stars:0}});
function move(p,pose,ms=100){
 now+=ms;
 host.observe(p,pose,now);
 Object.assign(p,pose,{updated:now});
}
function claim(p,kind,index=0,extra={}){
 return host.collect(p,{kind,index,x:p.x,y:p.y,z:p.z,...extra},now);
}
function pin(p,id){
 const [x,y,z]=decks[id];
 move(p,{...start,x,y,z},8000);
 return claim(p,'pin',id,{stars:99999});
}

const a=player(),b=player();
assert.equal(Object.keys(decks).length,105);
move(a,start);
assert.equal(claim(a,'pin',2),null);
assert.equal(claim(a,'land'),null);
for(const id of Object.keys(decks)){
 assert.equal(pin(a,Number(id)),1);
 assert.equal(claim(a,'pin',Number(id)),null);
}
assert.equal(a.profile.stars,105);
assert.equal(saves,105);
move(b,start);
fail=true;
assert.equal(pin(b,2),null);
assert.equal(b.profile.stars,0);
fail=false;
assert.equal(pin(b,2),1);
move(b,start); // Fall or retry to the base is still the same run.
assert.equal(pin(b,2),null);
claim(b,'restart');
move(b,start);
assert.equal(pin(b,2),1);
assert.equal(a.profile.stars,105);
move(a,summit,4000);
move(a,launch);
assert.equal(claim(a,'ring',0),null);
for(const [i,[x,y,z,r,ordinary,dx]] of gates.entries()){
 move(a,{...launch,x:x+dx,y,z,dive:y<100?'chute':'fall'},2400);
 assert.equal(claim(a,'ring',i,{x:x+dx+r+12}),null);
 assert.equal(claim(a,'ring',i,{earned:99999}),dx?10:ordinary);
 assert.equal(claim(a,'ring',i,{x}),null);
}
assert.equal(a.profile.stars,205);
move(a,{...launch,x:0,y:.4,z:12,dive:'chute'},3200);
assert.equal(claim(a,'land',0,{y:0}),50);
assert.equal(claim(a,'land',0,{y:0}),null);
assert.equal(a.profile.stars,255);
assert.equal(b.profile.stars,2);
assert.equal(gates.reduce((total,g)=>total+g[4],0),84);
for(const [d,n] of [[0,50],[1.35,50],[1.36,49],[3.25,25],[5.15,1],[5.16,0],[55,0]])assert.equal(landingStars(d),n);
for(let i=1;i<600;i++)assert(landingStars(i/100)<=landingStars((i-1)/100));
move(b,summit); // Arriving directly at the summit cannot unlock rewards.
move(b,launch);
move(b,{...launch,y:836,z:28},5000);
assert.equal(claim(b,'ring'),null);
console.log('PASS 105 + 100 + 50 Stars, smaller forks, taper, duplicate claims, profile isolation, save rollback');
