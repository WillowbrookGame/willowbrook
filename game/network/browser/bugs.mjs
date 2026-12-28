import {readFileSync} from 'node:fs';
import {randomBytes, randomInt} from 'node:crypto';

import route from './woods_route.json' with {type:'json'};
import grounds from './bug_sites.json' with {type:'json'};
import camp from './camp_sites.json' with {type:'json'};
import catalog from './bug_catalog.json' with {type:'json'};

const {sites,cover,banks,replacementDistance} = grounds;
const {spots} = camp;
const {arc,slack,species,stand,contact,attention,museum,rareRoll,ordinaryLimit} = catalog;
const id = () => randomBytes(9).toString('hex');
const near = (a,b) => Math.hypot(a.x-b.x,a.z-b.z);
const distance = (a,[x,z]) => Math.hypot(a.x-x,a.z-z);
const ground = (p,now) => (p.zone==='woods'||p.zone==='museum') && p.grounded && !p.camp?.pose &&
  now-p.updated<1300 && Math.abs(p.y)<.36;
const empty = () => ({owned:false,out:false,items:[],counts:Array(species.length).fill(0),receipts:[],rev:0});
function book(p) {
  const old=p.profile.bugBook ?? empty();
  // The first release stored exactly three counters. Keep those IDs stable.
  if(old.counts.length>=species.length)return old;
  return {...old,counts:Array.from(species,(_,i)=>old.counts[i]??0)};
}

// Time, distance along a prechecked line and normalized altitude.
// Reversals and rests stay on the same clear segment as the sweep test.
export function feeding(kind,t) {
  const keys=species[kind].trail;
  if(!keys.length)return [t*t*(3-2*t),kind===2?.65*Math.sin(Math.PI*t):0];
  for(let i=1;i<keys.length;i++){
    const [a,x,h]=keys[i-1],[b,y,k]=keys[i];
    if(t>b)continue;
    const u=(t-a)/(b-a), f=u*u*(3-2*u);
    return [x+(y-x)*f,h+(k-h)*f];
  }
  return [1,0];
}

export function chooseKind(candidates,streak,roll=Math.random()) {
  const rare=streak>=ordinaryLimit||roll<rareRoll;
  const habitats=new Set(candidates.map(i=>banks[i]));
  const kinds=species.flatMap((s,i)=>s.rare===rare&&habitats.has(s.habitat)?[i]:[]);
  return kinds[randomInt(kinds.length)];
}
const sameRoom = (a,b) => (a.gallery??0)===(b.gallery??0);
const picture = ({kind,seed,id,site}) => ({kind,seed,id,site,version:1});
const validId = s => typeof s==='string' && /^[a-zA-Z0-9_-]{1,40}$/.test(s);

export function clear(a,b) {
  // Segment versus the authored trunk, tent and log footprints.
  return !cover.some(([x,z,w,h])=>{
    let lo=0,hi=1;
    for(const [k,c,r] of [['x',x,w/2],['z',z,h/2]]){
      const d=b[k]-a[k], offset=c-a[k];
      if(Math.abs(d)<1e-6){ if(Math.abs(offset)>r)return false; continue; }
      const u=(offset-r)/d,v=(offset+r)/d;
      lo=Math.max(lo,Math.min(u,v));hi=Math.min(hi,Math.max(u,v));
    }
    return lo<=hi;
  });
}

// Distance to the whole stroke, including the segment between two slow frames.
export function crosses(p,b) {
  const dx=b.x-p.x,dz=b.z-p.z;
  const x=-dx*Math.cos(p.yaw)+dz*Math.sin(p.yaw);
  const y=-dx*Math.sin(p.yaw)-dz*Math.cos(p.yaw);
  return clear(p,b) && arc.slice(1).some(([u,v],i)=>{
    const [a,c]=arc[i], m=u-a,n=v-c;
    const t=Math.min(1,Math.max(0,((x-a)*m+(y-c)*n)/(m*m+n*n)));
    return Math.hypot(x-a-m*t,y-c-n*t)<=slack;
  });
}

// Enforce the separation on every possible landing, even after two dodges.
// The last escape stays protected across other catches and quiet migrations.
export function availableSites(occupied,recent,departures) {
  return sites.map((_,i)=>i).filter(i=>!occupied.has(i)&&!recent.includes(i)&&
    departures.every(at=>sites[i].every(pt=>distance(at,pt)>=replacementDistance)));
}

export function createBugs(store, intro=process.env.WILLOWBROOK_BUG_INTRO) {
  const live=[], recent=[], pending=[], guests=new Map();
  let people=[],last=0,serial=0,streak=0;
  const departures={};
  const shows=new Map();
  // A short-lived invitation borrows the resident's route, never its ownership.
  const visits=new Map();
  function perform(p,op,key,now,id=''){
    visits.set(p,{actor:p.profile.id,room:p.gallery,op,key,start:now,id});
  }
  function pruneVisits(now,all){
    for(const [p,v] of visits)if(p.gallery!==v.room||now-v.start>=museum.actions[v.op]||
      (all&&!all.includes(p)))visits.delete(p);
  }
  function forgetResident(room,id){
    for(const [p,v] of visits)if(v.room===room&&v.id===id)visits.delete(p);
  }
  let standings=null;
  const bell=museum.centre.map((x,i)=>x+museum.bell[i]);
  function spawn(now) {
    const busy=people.flatMap(p=>[
      ...(p.camp?.joined?p.camp.round?.spots??[]:[]),
      ...(p.camp?.tracking?p.camp.hunt?.spots??[]:[])
    ]).map(i=>spots[i]).filter(Boolean);
    const occupied=new Set(live.map(o=>o.site));
    const used=new Set(live.map(o=>banks[o.site]));
    let choices=availableSites(occupied,recent,Object.values(departures));
    // Preferences can yield to each other, never to the exclusion radius.
    function prefer(predicate){
      const matches=choices.filter(predicate);
      if(matches.length)choices=matches;
    }
    prefer(i=>sites[i].every(pt=>busy.every(q=>distance(q,pt)>2.75)));
    prefer(i=>sites[i].every(pt=>people.every(p=>distance(p,pt)>6)));
    prefer(i=>sites[i].every(pt=>live.every(o=>distance(o,pt)>7)));
    prefer(i=>!used.has(banks[i]));
    // In the local approach exercise, start facing the stand across the trail.
    const trail=serial===0&&intro==='trail';
    const standIntro=serial===0&&(intro===true||intro==='1');
    const kind=trail?2:standIntro?0:chooseKind(choices,streak);
    serial++;
    if(!trail&&!standIntro)streak=species[kind].rare?0:streak+1;
    prefer(i=>banks[i]===species[kind].habitat);
    const site=trail?8:standIntro?0:choices[randomInt(choices.length)];
    const [x,z]=sites[site][0];
    live.push({id:id(),site,kind,x,z,y:species[kind].height,seed:randomInt(1,2147483647),
      yaw:trail?Math.atan2(stand[0]-x,stand[1]-z):Math.random()*Math.PI*2,
      scares:0,alert:false,flight:0,perch:0,calm:0,
      migration:now+randomInt(90000,135000),feedAt:now+(trail?16500:randomInt(3700,6700))});
  }
  function retire(b,now,reason='migration') {
    departures[reason]={x:b.x,z:b.z};
    recent.push(b.site);
    if(recent.length>10)recent.shift();
    live.splice(live.indexOf(b),1);
    if(live.length<targetCount())spawn(now);
  }
  const targetCount=()=>people.length<2?4:people.length<5?5:6;
  function flee(b,threat,now) {
    if(b.calm>now||b.route?.dodge)return;
    if(b.scares===2){retire(b,now,'escape');return;}
    const next=sites[b.site].map(([x,z],i)=>({x,z,i})).filter(q=>near(b,q)>.7&&clear(b,q))
      .sort((a,c)=>near(c,threat)-near(a,threat))[0];
    b.alert=false;
    b.trip=0;
    if(!next){ b.calm=now+900; return; }
    b.route={start:now,x:b.x,z:b.z,next,dodge:true,ms:attention.dodgeMs};
    b.perch=next.i;
    b.yaw=Math.atan2(next.x-b.x,next.z-b.z);
    b.calm=now+attention.dodgeMs+attention.pauseMs[b.scares++];
    b.feedAt=b.calm+randomInt(2100,3900);
    b.migration=now+100000;
  }
  function forage(b,now){
    const index=(b.perch+randomInt(1,3))%3;
    const [x,z]=sites[b.site][index];
    const next={x,z,i:index};
    b.feedAt=now+species[b.kind].feedMs+randomInt(1800,4100);
    if(!clear(b,next))return;
    b.route={start:now,x:b.x,z:b.z,next,dodge:false,ms:species[b.kind].feedMs};
    b.perch=index;
    b.yaw=Math.atan2(x-b.x,z-b.z);
  }
  function approach(p,pose,now) {
    if(pose.zone!==p.zone){
      visits.delete(p);
      p.gallery=0;p.bugAction=null;p.bugRev=null;p.bugReply=null;p.sneak=false;
    }
    if(pose.zone!=='woods'&&pose.zone!=='museum')return;
    if(!store && p.campKey) {
      // Reuse the invite's reconnect lifetime. A guest may visit Town in
      // between. A stale camp snapshot must never undo a museum placement.
      const saved=guests.get(p.campKey);
      if(saved && !p.profile.bugBook)p.profile.bugBook=saved.profile.bugBook;
      guests.set(p.campKey,{profile:p.profile,until:now+120000});
    }
    const elapsed=Math.max(30,now-p.updated);
    p.approach=null;
    if(pose.zone!=='woods'||p.zone!=='woods'||!pose.moving||!pose.grounded||p.gallery)return;
    const speed=near(p,pose)*1000/elapsed;
    if(speed>.18 && speed<12)p.approach={x:p.x,z:p.z,speed,until:now+155};
  }
  function pressure(b,now) {
    let strongest=0,threat=null;
    const kind=species[b.kind];
    for(const p of people){
      const a=p.approach;
      if(!a||now>a.until||!p.moving||!ground(p,now)||!book(p).out)continue;
      const d=near(b,p);
      const facing=(p.x-b.x)*Math.sin(b.yaw)+(p.z-b.z)*Math.cos(b.yaw);
      // A rush is audible from the side. Coming up behind buys more time.
      const running=a.speed>attention.runSpeed;
      const rear=running?attention.runBehind:attention.behind;
      const scale=facing>.5*d?1:facing<-.5*d?rear:attention.side;
      const range=scale*(running?kind.runRange:a.speed>attention.walkSpeed?attention.walkRange:kind.sight);
      if(d>=range||d>=near(a,b)-.002||!clear(b,p))continue;
      const score=range-d;
      if(score>strongest){strongest=score;threat=p;}
    }
    if(!threat){
      if(!b.alert)return;
      // Stop for a beat and it looks away. Releasing the stick for just
      // one network frame does not reset the whole warning.
      if(now-b.lastSeen>=attention.freezeMs){
        b.alert=false;
        b.yaw=b.away;
        b.feedAt=now+randomInt(1800,2800);
      }
      return;
    }
    b.lastSeen=now;
    b.away=Math.atan2(b.x-threat.x,b.z-threat.z);
    if(!b.alert){
      if(b.route){
        b.route=null;
        b.trip=0;
        b.flight=0;
        b.y=kind.height;
      }
      const rushing=threat.approach.speed>attention.runSpeed;
      const warning=rushing?kind.runWarningMs:attention.walkWarningMs;
      b.alert=true;
      b.deadline=now+(b.scares===2?attention.lastWarningMs:warning);
    }
    if(now>=b.deadline)flee(b,threat,now);
  }
  function save(p,next,key,verdict,item=null) {
    standings=null;
    next.rev++;
    next.receipts=[{key,verdict,item},...next.receipts.slice(0,23)];
    const previous=p.profile.bugBook;
    p.profile.bugBook=next;
    if(store){
      try{store.save();}
      catch{
        let committed=false;
        try{
          const data=JSON.parse(readFileSync(store.accountFile,'utf8'));
          committed=data.profiles[p.profile.username]?.bugBook?.receipts[0].key===key;
        }catch{}
        if(!committed){p.profile.bugBook=previous;return false;}
      }
    }
    return true;
  }
  function reply(p,key,verdict,item=null) {
    p.bugReply={key,verdict,item};
    if(p.bugAction?.key===key)Object.assign(p.bugAction,{verdict,item});
    return verdict;
  }
  function resolve({p,key,target,pose,level},now) {
    if(!people.includes(p)||!p.profile||!book(p).out||p.bugAction?.key!==key||
      !ground(p,now)||near(p,pose)>1.05)return reply(p,key,'cancel');
    const b=live.find(o=>o.id===target);
    if(target&&!b)return reply(p,key,'late');
    if(b&&crosses(pose,b)&&Math.abs(b.y-level)<.68&&clear(p,b)){
      const next=structuredClone(book(p));
      const item={...picture(b),home:false};
      if(next.items.length>=1000)return reply(p,key,'full');
      next.items.push(item);
      next.counts[b.kind]++;
      // Transactions are synchronous and processed in arrival order. Never
      // publish a removal or let another sweep run between write and retirement.
      if(!save(p,next,key,'caught',item))return reply(p,key,'save');
      retire(b,now,'catch');
      return reply(p,key,'caught',item);
    }
    const closest=live.filter(o=>near(o,pose)<2.27&&clear(pose,o))
      .sort((a,c)=>near(a,pose)-near(c,pose))[0];
    if(closest)flee(closest,pose,now);
    return reply(p,key,'miss');
  }
  function tick(all,now) {
    // All lobby visitors share a single ranking for this world snapshot.
    standings=null;
    people=all.filter(p=>p.zone==='woods'&&!p.gallery);
    for(const [k,g] of guests)if(g.until<now)guests.delete(k);
    for(const [room,end] of shows)if(now>=end)shows.delete(room);
    // Revoke visits before the host builds any room-specific presence lists.
    for(const p of all)if(p.gallery && p.gallery!==p.profile.id &&
      !directory().some(q=>q.id===p.gallery))p.gallery=0;
    pruneVisits(now,all);
    if(!people.length){pending.length=0;return;}
    while(live.length<targetCount())spawn(now);
    for(const b of live)if(b.route){
      const r=b.route,t=Math.min(1,(now-r.start)/r.ms);
      const [f,lift]=r.dodge?[t*t*(3-2*t),Math.sin(Math.PI*t)]:feeding(b.kind,t);
      b.x=r.x+(r.next.x-r.x)*f;b.z=r.z+(r.next.z-r.z)*f;
      b.trip=r.dodge||t===1?0:t;
      b.flight=lift;
      b.y=species[b.kind].height+b.flight*species[b.kind].flight;
      if(t===1){b.route=null;b.flight=0;}
    }
    while(pending[0]?.due<=now)resolve(pending.shift(),now);
    // Sample pressure on every world snapshot, including the short run-up
    // between entering sight and reaching the net's outer edge.
    const idleTick=now-last>=145;
    if(idleTick)last=now;
    for(const b of [...live]){
      if(b.route?.dodge||b.calm>now)continue;
      pressure(b,now);
      if(!idleTick||!live.includes(b)||b.alert||b.route)continue;
      if(now>b.migration&&!people.some(p=>near(p,b)<6))retire(b,now);
      else if(now>=b.feedAt&&people.some(p=>near(p,b)<14))forage(b,now);
    }
  }
  const residents=profile=>(profile?.bugBook?.items??[]).filter(i=>i.home);
  function directory() {
    const profiles=store?Object.values(store.state.profiles):[...guests.values()].map(g=>g.profile);
    return profiles.filter(q=>!q.disabled&&q.bugBook?.visitors!==false&&
      (q.bugBook?.owned||q.bugBook?.visitors===true));
  }
  function gardenStandings() {
    if(standings)return standings;
    // Private cases stay private. Only full rooms show the lifetime tiebreak.
    const rows=directory().map(q=>{
      const list=residents(q), star=list.find(r=>r.portrait)??list[0];
      const portrait=star?{kind:star.kind,seed:star.seed}:null;
      const row={owner:q.id,name:q.username,total:list.length,portrait,rank:0};
      if(list.length===museum.capacity)row.caught=q.bugBook.counts.reduce((sum,n)=>sum+n,0);
      return row;
    });
    rows.sort((a,b)=>b.total-a.total||(b.caught??0)-(a.caught??0)||a.owner-b.owner);
    // Equal scores share a place. The permanent profile ID only settles
    // which door to use if a tie straddles the last available doorway.
    rows.forEach((row,i)=>{
      const prev=rows[i-1];
      if(row.total)row.rank=prev?.total===row.total&&prev.caught===row.caught?prev.rank:i+1;
    });
    standings=rows;
    return rows;
  }
  function handle(p,m,now) {
    if((p.zone!=='woods'&&p.zone!=='museum')||!validId(m.key))return;
    const key=m.key,op=m.action;
    const old=book(p);
    if(op==='state'){p.bugRev=null;p.rosterRev=null;return;}
    // Acknowledge only the list sent for this visit. Older clients never
    // acknowledge, so they keep getting complete world snapshots.
    if(op==='roster'){
      if(p.gallery&&m.owner===p.gallery&&m.rev===p.sentRosterRev)p.rosterRev=m.rev;
      return;
    }
    if(p.bugReply?.key===key)return;
    const prior=old.receipts.find(r=>r.key===key);
    if(prior)return reply(p,key,prior.verdict,prior.item);
    if(p.bugAction?.key===key)return;
    const reject=()=>reply(p,key,'cancel');
    if(!ground(p,now))return reject();
    const inside=p.zone==='museum';
    if(inside!==['hand','bye','cheer','bell','enter','exit','return','place','release','visitors','portrait'].includes(op))return reject();
    if(op==='visitors'){
      if(p.gallery!==p.profile.id||typeof m.open!=='boolean')return reject();
      const next=structuredClone(old);
      next.visitors=m.open;
      return reply(p,key,save(p,next,key,op)?op:'save');
    }
    if(op==='hand'||op==='cheer'||op==='bye'){
      if(!p.gallery)return reject();
      pruneVisits(now);
      const v=visits.get(p);
      if(op==='bye'){
        if(v?.op!=='hand'||v.key!==m.visit)return reject();
        v.start=Math.min(v.start,now-museum.goodbyeMs);
        return reply(p,key,op);
      }
      if(v)return reply(p,key,'busy');
      const concert=now<(shows.get(p.gallery)??0);
      if(op==='cheer'){
        if(!concert)return reject();
        perform(p,op,key,now);
      }else{
        const owner=p.gallery===p.profile.id?p.profile:directory().find(q=>q.id===p.gallery);
        if(concert||!validId(m.id)||!residents(owner).some(i=>i.id===m.id))return reject();
        for(const other of visits.values())if(other.room===p.gallery&&other.id===m.id)
          return reply(p,key,'busy');
        perform(p,op,key,now,m.id);
      }
      return reply(p,key,op);
    }
    if(op==='bell'){
      if(!p.gallery||distance(p,bell)>2.7||shows.has(p.gallery))return reject();
      shows.set(p.gallery,now+museum.showMs);
      return reply(p,key,'bell');
    }
    if(op==='exit'&&p.gallery){visits.delete(p);p.gallery=0;return reply(p,key,'exit');}
    if(op==='enter'&&!p.gallery&&museum.lobby.some(at=>distance(p,at)<3.)&&
      (m.owner===p.profile.id||directory().some(q=>q.id===m.owner))){
      p.gallery=m.owner;p.bugAction=null;
      p.rosterRev=null;p.sentRosterRev=null;
      return reply(p,key,'enter');
    }
    if(op==='sneak'&&!p.gallery&&old.out){p.sneak=m.on===true;return reply(p,key,'sneak');}
    if(op==='sweep'){
      if(!old.out||p.gallery||now<(p.nextSwing??0)||m.target!==''&&!validId(m.target))return reject();
      const pose={x:p.x,z:p.z,yaw:p.yaw};
      const b=live.find(q=>q.id===m.target);
      const level=b?.y??.47;
      // A noisy lunge gives a nearby insect a head start during wind-up.
      // The net can still intercept its real path. Never auto-spend the last leaf.
      const a=p.approach;
      if(b&&b.scares<2&&a&&now<=a.until&&p.moving&&a.speed>attention.runSpeed&&
        near(b,p)<near(b,a)&&crosses(p,b))flee(b,p,now);
      p.bugAction={key,start:now,op,level};
      p.nextSwing=now+820;
      pending.push({p,key,pose,level,target:m.target,due:now+1000*(contact[0]+contact[1])/2});
      return;
    }
    if(p.bugAction?.op==='sweep'&&!p.bugAction.verdict&&now-p.bugAction.start<650)return reject();
    const next=structuredClone(old);
    let swappedId;
    if(['draw','stow','pickup'].includes(op)){
      if(p.gallery||old.out===(op!=='stow')||(op==='pickup'?old.owned||distance(p,p.riverValley?route.valley.stand:stand)>2.27:!old.owned))return reject();
      next.owned=true;
      next.out=op!=='stow';
    }else{
      if(p.gallery!==p.profile.id)return reject();
      const item=next.items.find(b=>b.id===m.id);
      if(!item)return reject();
      if(op==='portrait'&&item.home){
        for(const resident of next.items)delete resident.portrait;
        item.portrait=true;
      }else if(op==='release'&&m.confirm===item.id&&!item.home)next.items.splice(next.items.indexOf(item),1);
      else if(op==='return'&&item.home){item.home=false;delete item.portrait;}
      else if(op==='place'&&!item.home){
        const here=next.items.filter(i=>i.home&&i.kind===item.kind);
        if(here.length>=4){
          const swap=here.find(i=>i.id===m.swap);
          if(!swap)return reply(p,key,'limit');
          swappedId=swap.id;
          swap.home=false;delete swap.portrait;
        }
        item.home=true;
      }else return reject();
    }
    if(!save(p,next,key,op))return reply(p,key,'save');
    if(op==='place'){
      if(swappedId)forgetResident(p.gallery,swappedId);
      perform(p,op,key,now,m.id);
    }else if(op==='return')forgetResident(p.gallery,m.id);
    if(['draw','stow','pickup'].includes(op)){
      p.sneak=false;p.bugAction={key,start:now,op,level:.47};p.nextSwing=now+710;
    }
    return reply(p,key,op);
  }
  function view(p,now) {
    const old=book(p);
    const data={self:p.profile.id,visitors:old.visitors??old.owned,
      owned:old.owned,out:p.zone==='woods'&&old.out,rev:old.rev,guest:!store,room:p.gallery||0,reply:p.bugReply??null,
      wild:[],hunters:[],doors:[],residents:[],clock:now%600000};
    if(p.bugRev!==old.rev){
      data.items=old.items;data.counts=old.counts;p.bugRev=old.rev;
    }
    if(p.gallery){
      const owner=p.gallery===p.profile.id?p.profile:directory().find(q=>q.id===p.gallery);
      data.gardenRev=owner?.bugBook?.rev??0;
      if(p.rosterRev===data.gardenRev)delete data.residents;
      else {
        data.residents=residents(owner);
        p.sentRosterRev=data.gardenRev;
      }
      data.visits=[];
      for(const {actor,room,op,key,start,id} of visits.values()){
        if(room===p.gallery&&now-start<museum.actions[op])
          data.visits.push({actor,op,key,id,age:Math.max(0,now-start)/1000});
      }
      data.showMs=Math.max(0,(shows.get(p.gallery)??0)-now);
      data.owner=owner?.username??'Camper';
    }else if(p.zone==='museum'){
      const ranked=gardenStandings();
      data.gardenRank=ranked.find(row=>row.owner===p.profile.id)?.rank??0;
      // The directory includes offline gardens. Size it for saved profiles.
      data.doors=ranked.filter(row=>row.owner!==p.profile.id).slice(0,museum.directoryLimit);
    }else{
      data.wild=live.map(b=>({...picture(b),x:b.x,y:b.y,z:b.z,yaw:b.yaw,scares:b.scares,alert:b.alert,flight:b.flight,trip:b.trip??0}));
      for(const q of people){
        const act=q.bugAction;
        const action=act&&now-act.start<1900?{...act,age:(now-act.start)/1000}:null;
        data.hunters.push({id:q.profile.id,out:book(q).out,slow:!!q.sneak,action});
      }
    }
    return data;
  }
  return {approach,tick,handle,view,sameRoom};
}
