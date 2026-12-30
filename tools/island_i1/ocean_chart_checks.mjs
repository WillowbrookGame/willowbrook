// Local O6 crossing checks. node ocean_chart_checks.mjs STAGE
import assert from 'node:assert/strict';
import {Crossing} from './voyage_cross.mjs';
import {islandTravel} from './connected_host.mjs';
let w,q,last,dives=0;
const join=Crossing.prototype.join;
Crossing.prototype.join=function(key){w=this;q=join.call(w,key);return q;};
const profile={id:1,username:'guest',islandPort:'pier',diveIntroduction:true,diveStyle:{dives:8,look:'11001'}};
const host=islandTravel(process.argv[2],{oceanEntry:true,openOcean:true})({
 accounts:{state:{profiles:{guest:profile}},save(){}},pets:{companion:()=>null},character:()=>'female-b',
 admitted:()=>true,send:(_,m)=>last=m,fishing:{close(){},visual:()=>({})},rally:{leave(){}},progress:()=>({}),logDive:()=>dives++
});
const p={profile,zone:'beach',x:-11,z:4};
const cmd=(op,extra={})=>host.handle(p,{op,...extra});
const g=host.chart;
try{
 // W2. Rejected entry cannot create a ticket. Losing transport while
 // wading or diving restores only the dry berth and previously saved gear.
 p.z=20;
 cmd('open',{surf:true});
 assert.equal(last.status,'denied');
 assert(!host.active(p));
 for(const equipped of [false,true]){
   profile.platformGear=equipped;
   Object.assign(p,{zone:'beach',x:43.38093,z:3.5});
   cmd('open',{surf:true});
   assert(q.rest?.kind==='swim'&&q.ticket);
   if(equipped){
     cmd('submerge');
     assert.equal(last.status,'wet');
     assert(host.diveTicket(p));
     assert(host.accepts(p,last.entry,Date.now()));
   }
   host.leave(p);
   assert.equal(profile.islandPort,'pier');
   assert.equal(!!profile.platformGear,equipped);
   assert(!host.active(p)&&!host.diving(p)&&!host.recovery(p)&&!dives);
 }
 delete profile.platformGear;
 Object.assign(p,{zone:'beach',x:-11,z:4});
 console.log('PASS inland rejection, wet disconnect with and without gear, dry re-entry and no unearned dive');
 cmd('open',{surf:true});
 assert(q.rest&&q.ticket&&!q.diving&&last.state.rescue.exit.walk);
 const start=q.rest;
 cmd('pickup',{action:'land',ticket:q.ticket,dock:'snow'});
 assert(q.rest===start);
 cmd('pickup',{action:'land',ticket:q.ticket,dock:'home'});
 cmd('exit');
 assert(last.walk&&last.terminal==='beach'&&!dives);
 console.log('PASS beach wade, rejected remote climb and return to same shoreline');
 p.zone='beach';cmd('open',{surf:true});
 const go=(x,z)=>{
   while(true){
     const dx=x-q.rest.x-g.deck.x,dz=z-q.rest.z-g.deck.z;
     const d=Math.hypot(dx,dz);
     if(d<.01)break;
     w.tick+=17;
     const before=q.rest,r=Math.min(1,1.25/d);
     cmd('paddle',{x:before.x+dx*r,z:before.z+dz*r,yaw:0});
     assert.notEqual(q.rest,before,'land at '+JSON.stringify(before));
   }
 };
 for(const a of [[22,183],[-69,261],[-156,417],[-248,570],[-267,587]])go(...a);
 assert.equal(g.water(-267,587),4);
 assert(!g.exit({x:-267,z:587}));
 go(-268,587);
 const before=q.rest;
 w.tick+=30;
 cmd('paddle',{x:q.rest.x-1,z:q.rest.z,yaw:0});
 assert.equal(q.rest,before);
 for(const a of [[-254,605],[-263,622],[-269,623],g.ladders.snow])go(...a);
 cmd('pickup',{action:'land',ticket:q.ticket,dock:'snow'});
 assert(!q.rest&&q.port==='snow'&&profile.islandPort==='snow'&&!dives);
 console.log('PASS complete paddle route, solid cliff, missed dock, Snowbell ladder and zero dive credit');
 cmd('ladder');
 assert(q.rest&&q.port==='reef'&&q.lastDry==='snow');
 host.leave(p);
 assert(profile.islandPort==='snow');
 cmd('resume');
 assert(!q.rest&&q.port==='snow');
 console.log('PASS ladder departure and dry Snowbell reconnect');
 // A diver can pass below the glass. Surface swimmers cannot cut through
 // the deck, and neither the seabed nor the jetty becomes permeable.
 const [lx,lz]=g.ladders.reef;
 for(const [dx,dz] of [[.9,-8],[0,-3],[0,-11],[6,-8],[0,-19]]){
   const x=lx+dx,z=lz+dz;
   const u=(x-g.reef[0])*g.c+(z-g.reef[1])*g.s,v=(z-g.reef[1])*g.c-(x-g.reef[0])*g.s;
   assert(!g.water(x,z)&&!g.pose({x:u,z:v,y:-.4}));
   assert.equal(!!g.pose({x:u,z:v,y:-1.4}),dz!==-19);
   assert(!g.pose({x:u,z:v,y:g.floor(u,v)-1}));
 }
 console.log('PASS dive under observation glass, ceiling, floor, surface and jetty');
 for(const [name,[x,z]] of Object.entries(g.ladders)){
   const u=(x-g.reef[0])*g.c+(z-g.reef[1])*g.s,v=(z-g.reef[1])*g.c-(x-g.reef[0])*g.s;
   assert(g.pose({x:u,z:v,y:-.42}),name);
   assert(!g.pose({x:u,z:v,y:g.floor(u,v)-1}));
 }
 assert(!g.pose({x:1200,z:0,y:-1})&&!g.pose({x:NaN,z:0,y:-1}));
 console.log('PASS extended water pose at all four ladders, below-bed and outside positions denied');
}finally{
 host.close();
 Crossing.prototype.join=join;
}
