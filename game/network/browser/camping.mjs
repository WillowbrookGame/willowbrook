import {createWildlight} from './wildlight.mjs';
import {randomInt,randomBytes} from 'node:crypto';
import sites from './camp_sites.json' with {type:'json'};
import {hasCompletedPaddleHunt} from './woods.mjs';

const distance=(p,[x,z])=>Math.hypot(p.x-x,p.z-z);
const near=(p,at,r)=>Math.abs(p.y)<1 && distance(p,at)<=r;
const adjacent=sites.fox.map((_,i)=>sites.links.filter(e=>e.includes(i)).map(([a,b])=>a===i?b:a));
const pick=(list,random)=>list[random(list.length)];

// One spot per area. Keep the last three trails out of the draw.
export function drawTrail(recent=[],random=randomInt){
  const result=[],areas=new Set();
  const indices=sites.spots.map((_,i)=>i);
  while(result.length<3){
    const candidates=indices.filter(i=>{
      const p=sites.spots[i];
      return !areas.has(p.area)&&result.every(j=>distance(p,[sites.spots[j].x,sites.spots[j].z])>=9);
    });
    if(!candidates.length)throw Error('Insufficient Firefly Chorus areas');
    let pool=candidates;
    for(const trail of recent){
      const next=pool.filter(i=>!trail.includes(i));
      if(next.length)pool=next;
    }
    const i=pick(pool,random);
    result.push(i);
    areas.add(sites.spots[i].area);
  }
  return result;
}

// Use each sky picture once. Pick the penultimate note last so adjacent
// tones are always distinct, even when the first and last notes match.
export function drawCalls(random=randomInt){
  const available=[0,1,2];
  return [0,1,2].map(start=>{
    const [last]=available.splice(random(available.length),1);
    const melody=[start];
    while(melody.length<1+start)melody.push((melody.at(-1)+1+random(2))%3);
    const bridge=[0,1,2].filter(n=>n!==melody.at(-1)&&n!==last);
    return [...melody,pick(bridge,random),last];
  });
}

function joinTrail(c,round){
  if(c.round!==round){
    c.round=round;
    c.mask=0;
    c.ownOrder=[];
  }
  c.joined=true;
}

// All destinations are authored. Walk one safe edge at a time, even when
// following someone or changing our mind in the middle of an approach.
function createMaple(random){
  let at=0,goal=0,x=sites.fox[0][0],z=sites.fox[0][1],yaw=0,state='idle';
  let next=0,previous=0,wait=0,shy=0,calm=0;
  function pet(now){
    state='happy';wait=now+1300;goal=at;
  }
  function tick(people,now){
    if(now<next)return;
    const dt=Math.min(.45,Math.max(0,(now-previous)/1000));
    previous=now;next=now+250;
    const campers=people.filter(p=>near(p,sites.fire,13));
    const runner=campers.find(p=>p.camp.speed>3.5&&distance(p,[x,z])<3.3);
    if(runner&&now>shy&&state!=='happy'){
      shy=now+6500;calm=now+2200;wait=now+350;state='alert';
      const options=distance({x,z},sites.fox[at])<.03?adjacent[at]:[goal];
      goal=options.reduce((a,b)=>distance(runner,sites.fox[b])>distance(runner,sites.fox[a])?b:a);
    }
    if(now<wait)return;
    const [gx,gz]=sites.fox[goal],d=Math.hypot(gx-x,gz-z);
    if(d>.03){
      state=now<calm?'run':'walk';
      const step=Math.min(d,dt*(state==='run'?4:1.55));
      yaw=Math.atan2(gx-x,gz-z);x+=(gx-x)*step/d;z+=(gz-z)*step/d;
      return;
    }
    at=goal;x=gx;z=gz;
    if(now<calm){state='alert';return;}
    let best=null,score=Infinity;
    for(const p of campers){
      const c=p.camp;
      if(c.speed>1.5||now-c.still<1350)continue;
      const pos=c.pose==='sleep'?sites.beds[c.slot]:c.pose==='sit'?sites.seats[c.slot]:[p.x,p.z];
      const rank=Math.hypot(x-pos[0],z-pos[1])-(c.pose?12:0)-(c.trust?2:0);
      if(rank<score){score=rank;best={pos,c};}
    }
    if(best){
      const {pos,c}=best;
      const dist=i=>Math.hypot(sites.fox[i][0]-pos[0],sites.fox[i][1]-pos[1]);
      const target=sites.fox.map((_,i)=>i).reduce((a,b)=>dist(b)<dist(a)?b:a);
      if(target!==at && dist(at)>1.35){
        const queue=[[at]],seen=new Set([at]);
        for(const path of queue){
          const i=path.at(-1);
          if(i===target){goal=path[1];break;}
          for(const j of adjacent[i])if(!seen.has(j)){seen.add(j);queue.push([...path,j]);}
        }
        state='sniff';return;
      }
      yaw=Math.atan2(pos[0]-x,pos[1]-z);
      state=c.pose?'sleep':c.trust?'happy':'sniff';
      wait=now+(c.pose?4000:1200);
    }else{
      state=pick(['idle','sniff','idle'],random);goal=pick(adjacent[at],random);
      wait=now+1100+random(2600);
    }
  }
  return {tick,pet,view:()=>[+x.toFixed(3),+z.toFixed(3),+yaw.toFixed(3),state]};
}

export function createCamping(random=randomInt){
  const wild=createWildlight(random,drawTrail);
  const maple=createMaple(random),recent=[],memory=new Map();
  let serial=0,current=null,people=[],event=0,cue=null,started=null;
  const note=(kind,id,value=0)=>{cue=[++event,kind,id,value];};
  const personal=p=>p.camp.round;
  function guest(p,token){
    // Issued only after normal guest admission. Never restores identity or a wheel.
    p.campKey=typeof token==='string'&&memory.has(token)&&!memory.get(token).online?token:randomBytes(16).toString('hex');
    return p.campKey;
  }
  function enter(p,now){
    const key=p.campKey??p.profile.id;
    const c=memory.get(key)??{round:null,joined:false,mask:0,color:-1,trust:false,lamp:false};
    Object.assign(c,{online:p,pose:'',slot:-1,roast:0,turn:0,still:now,speed:0,until:Infinity});
    memory.set(key,c);p.camp=c;
  }
  function leave(p,now){
    const c=p.camp;
    if(c&&c.online===p){
      if(c.joined&&c.round)c.round.last=now;
      if(c.tracking)c.hunt.last=now;
      c.online=null;c.until=now+120000;
    }
    p.camp=null;
  }
  function move(p,pose,now){
    if(pose.zone!=='woods'){if(p.camp)leave(p,now);return;}
    if(!p.camp)enter(p,now);
    const c=p.camp;
    c.speed=p.zone==='woods'?distance(p,[pose.x,pose.z])*1000/Math.max(30,now-p.updated):0;
    if(c.speed>.25||pose.moving){
      c.still=now;
      if(c.pose){c.pose='';c.slot=-1;c.roast=0;}
    }
    if(!near(pose,sites.fire,9))c.roast=0;
  }
  function tick(all,now){
    for(const [k,c] of memory)if(now>c.until)memory.delete(k);
    people=all.filter(p=>p.zone==='woods'&&p.camp?.online===p);
    if(current&&now-current.last>120000&&![...memory.values()].some(c=>c.round===current&&c.joined&&c.online))current=null;
    wild.expire(memory,now);
    if(!people.length)return;
    started??=now;
    maple.tick(people.filter(p=>now-p.updated<1800),now);
  }
  const heat=(c,now)=>c.roast?1+Math.min(3,Math.floor((now-c.roast)/3300)):0;
  function handle(p,m,now){
    const c=p.camp;
    if(!c||c.online!==p||p.zone!=='woods')return;
    const action=m.action;
    if(action==='stand'){c.pose='';c.slot=-1;c.roast=0;return;}
    if(action==='leave'){if(c.joined&&c.round)c.round.last=now;c.joined=false;return;}
    if(now-p.updated>1800||!p.grounded||now<(c.cool??0))return;
    c.cool=now+90;
    const r=personal(p),here=near(p,sites.fire,9);
    if(typeof action==='string'&&action.startsWith('seek_'))return wild.handle(p,m,now);
    if(action==='lamp'){c.lamp=!c.lamp;return;}
    if(action==='answer'){
      if(!c.joined||!r||m.round!==r.id||!Number.isInteger(m.index)||m.index<0||m.index>2||c.pose)return;
      const i=m.index,s=sites.spots[r.spots[i]];
      if(!near(p,[s.x,s.z],2.8)||(c.mask&(1<<i)))return;
      const call=r.calls[i];
      if(!Array.isArray(m.notes)||m.notes.length!==call.length||!call.every((v,j)=>m.notes[j]===v))return;
      c.mask|=1<<i;r.last=now;c.lamp=true;
      c.ownOrder.push(i);
      if(!r.order.includes(i))r.order.push(i);
      return;
    }
    if(action==='pet'&&!c.pose&&near(p,maple.view(),2.8)){
      c.trust=true;maple.pet(now);note('pet',p.profile.id);return;
    }
    if(action==='join'&&current&&current.order.length<3){
      wild.pause(c,now);joinTrail(c,current);current.last=now;return;
    }
    if(!here)return;
    if(action==='start'&&m.round===(current?.id??0)&&(!current||current.order.length===3)){
      const spots=drawTrail(recent,random);
      recent.unshift(spots);recent.length=Math.min(recent.length,3);
      current={id:++serial,spots,order:[],last:now,calls:drawCalls(random)};
      wild.pause(c,now);joinTrail(c,current);
    }else if(action==='color'&&Number.isInteger(m.index)&&m.index>=0&&m.index<=(hasCompletedPaddleHunt(p.profile)?4:3)){
      c.color=m.index;
    }else if(action==='sit'||action==='sleep'){
      const slots=action==='sit'?sites.seats:sites.beds;
      const used=new Set([...memory.values()].filter(q=>q!==c&&q.online&&q.pose===action).map(q=>q.slot));
      const slot=slots.map((pos,i)=>({i,d:distance(p,pos)})).filter(v=>!used.has(v.i)).sort((a,b)=>{
        // Offer both tents first, then lay out overflow bags around the fire.
        const priority=action==='sleep'?Number(a.i>=2)-Number(b.i>=2):0;
        return priority||a.d-b.d;
      })[0];
      if(!slot)return 'All spots are busy. Try again in a moment.';
      c.slot=slot.i;c.pose=action;c.roast=0;c.still=now;c.speed=0;
    }else if(action==='roast'&&c.pose==='sit'&&!c.roast){c.roast=now;c.turn=0;}
    else if(action==='turn'&&c.roast){c.turn=1-c.turn;c.roast=Math.min(now,c.roast+1300);}
    else if((action==='eat'||action==='share')&&c.roast){
      const other=people.find(q=>q!==p&&near(q,sites.fire,9));
      if(action==='share'&&!other)return 'Invite a friend to the fire first.';
      note(action,action==='share'?other.profile.id:p.profile.id,heat(c,now));c.roast=0;
    }else if(action==='song'&&now>=(c.song??0)){
      note('song',p.profile.id);c.song=now+4000;
    }else if(action==='reply'&&c.joined&&r?.order.length){
      note('reply',p.profile.id,r.order.at(-1));
    }
  }
  function view(p,now){
    const c=p.camp;
    if(!c)return;
    const r=c.joined?c.round:null;
    return {seek:wild.view(c),phase:((now-(started??now))%480000)/480000,fox:maple.view(),cue,
      current:current?.id??0,open:!!current&&current.order.length<3,
      round:r?.id??0,spots:r?.spots??[],order:r?.order??[],mask:r?c.mask:0,
      ...(r?{calls:r.calls,ownOrder:c.ownOrder}:{}),
      rows:people.map(q=>{
        const a=q.camp;
        return [q.profile.id,a.pose,a.slot,a.color,a.lamp,heat(a,now),a.turn];
      })};
  }
  return {move,tick,view,handle,leave,guest};
}
