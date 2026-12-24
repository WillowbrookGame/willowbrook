// Wildlight Hide & Seek. Each player keeps a personal search in the shared
// clearing, including when somebody else moves on to the next round.
import sites from './camp_sites.json' with {type:'json'};

export function createWildlight(random,drawTrail){
  const decks=[[],[],[]],last=[],recent=[];
  let current=null,serial=0;
  function deal(family){
    const bag=decks[family];
    if(!bag.length)for(let n=0;n<4;n++)bag.push(family*4+n);
    let index=random(bag.length);
    if(bag[index]===last[family])index=(index+1)%4;
    return last[family]=bag.splice(index,1)[0];
  }
  function begin(now){
    const spots=drawTrail(recent,random);
    recent.unshift(spots);
    if(recent.length>3)recent.pop();
    const pool=[0,1,2].map(deal),animals=[],paths=[];
    for(let i=0;i<3;i++){
      animals.push(pool.splice(random(pool.length),1)[0]);
      const path=[random(3)],length=2+random(3);
      while(path.length<length)path.push((path.at(-1)+1+random(2))%3);
      paths.push(path);
    }
    return {id:++serial,spots,animals,paths,last:now,team:0};
  }
  function pause(c,now){
    if(c.tracking)c.hunt.last=now;
    c.tracking=false;
    c.look=null;
  }
  function expire(memory,now){
    if(current&&now-current.last>120000&&![...memory.values()].some(c=>c.hunt===current&&c.online&&c.tracking))current=null;
  }
  function handle(p,m,now){
    const c=p.camp;
    if(m.action==='seek_leave'){pause(c,now);return;}
    if(c.pose)return;
    if(m.action==='seek_start'||m.action==='seek_join'){
      if(m.round!==(current?.id??0))return;
      if(m.action==='seek_start'){
        if(current&&current.team!==7)return;
        current=begin(now);
      }else if(!current||current.team===7)return;
      if(c.joined)c.round.last=now;
      c.joined=false;
      if(c.hunt!==current)c.found=0;
      c.tracking=true;c.hunt=current;c.look=null;current.last=now;
      return;
    }
    const h=c.hunt;
    if(!c.tracking||m.round!==h.id||!Number.isInteger(m.index))return;
    const look=m.action==='seek_look';
    const i=look?m.index:Math.floor(m.index/3);
    if(i<0||i>=3||c.found&(1<<i))return;
    const spot=sites.spots[h.spots[i]];
    if(Math.abs(p.y)>1||Math.hypot(p.x-spot.x,p.z-spot.z)>4.35)return;
    if(look){
      c.look={i,ready:now+900+550*h.paths[i].length};
    }else if(m.action==='seek_find'&&c.look?.i===i&&now>=c.look.ready&&m.index%3===h.paths[i].at(-1)){
      c.found|=1<<i;
      c.album=(c.album??0)|(1<<h.animals[i]);
      c.look=null;
      h.team|=1<<i;h.last=now;
    }
  }
  function view(c){
    const h=c.tracking?c.hunt:null;
    const info={current:current?.id??0,open:!!current&&current.team!==7,round:h?.id??0,album:c.album??0};
    return h?{...info,animals:h.animals,spots:h.spots,paths:h.paths,mask:c.found,team:h.team}:info;
  }
  return {handle,view,pause,expire};
}
