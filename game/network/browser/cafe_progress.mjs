import {randomInt} from 'node:crypto';
import {readFileSync} from 'node:fs';

const TOAST=1, SOUP=2, COMBO=3, LEMONADE=4;
const id=x=>typeof x==='string'&&/^[0-9a-f]{24}$/.test(x);
const atCounter=(p,now)=>p.zone==='cafe'&&p.grounded&&now-p.updated<=1800&&now>=p.updated
 &&Math.abs(p.x+5.45)<1.25&&p.z> -5.18&&p.z< -3.84&&Math.abs(p.y)<.6;
const no=(error,retry=false)=>({error,retry});
const fresh=(shift,now)=>({shift,bag:[],ticket:null,readyAt:now,toast:0,cookAt:0,soupAt:null,
 portions:0,bowl:false,glass:false});
function nextDish(run,pick){
 if(!run.bag.length){
  run.bag=[TOAST,TOAST,SOUP,SOUP,LEMONADE,LEMONADE,COMBO];
  for(let i=run.bag.length-1;i>0;i--){const j=pick(i+1);[run.bag[i],run.bag[j]]=[run.bag[j],run.bag[i]];}
 }
 return run.bag.shift();
}
function drop(run,key,now){
 const waited=now-run.cookAt;
 switch(key){
  case 'butter:board': if(run.toast!==0)return false;run.toast=1;return true;
  case 'cheese:board': if(run.toast!==1)return false;run.toast=2;return true;
  case 'lid:board': if(run.toast!==2)return false;run.toast=3;return true;
  case 'sandwich:skillet': if(run.toast!==3)return false;run.toast=4;run.cookAt=now;return true;
  case 'spatula:skillet': if(run.toast!==4||waited<2950)return false;run.toast=5;run.cookAt=now;return true;
  case 'sandwich:plate': if(run.toast!==5||waited<2350)return false;run.toast=6;return true;
  case 'sandwich:scrap': if(![4,5].includes(run.toast)||waited<(run.toast===4?8800:8200))return false;run.toast=0;return true;
  case 'tomatoes:pot': if(run.soupAt!==null||run.portions>0)return false;run.soupAt=now;return true;
  case 'ladle:soup_bowl':
   if(run.soupAt!==null&&now-run.soupAt>=5050){run.portions=3;run.soupAt=null;}
   if(run.portions<1||run.bowl)return false;run.portions--;run.bowl=true;return true;
  case 'pitcher:glass': if(run.glass)return false;run.glass=true;return true;
  default:return false;
 }
}
export function createCafeProgress(store,{pick=randomInt}={}){
 const runs=new WeakMap();
 function apply(peer,m,now){
  const p=peer.profile, op=m.operation;
  const fields={start:[],pause:[],end:[],order:['ticket'],prep:['source','target'],serve:['ticket','dish']};
  if(!p||!Object.hasOwn(fields,op)||!id(m.shift)||
   Object.keys(m).some(k=>!['type','action','operation','shift',...fields[op]].includes(k)))
   return no('Invalid Cafe request.');
  if((op==='order'||op==='serve')&&!id(m.ticket))return no('Invalid Cafe ticket.');
  const receipts=Array.isArray(p.cafeReceipts)?p.cafeReceipts:[];
  const receipt=op==='serve'&&receipts.find(r=>r.ticket===m.ticket&&r.shift===m.shift);
  if(receipt&&receipt.dish===m.dish)return {earned:receipt.earned,complete:true};
  const run=runs.get(peer);
  if(op==='end'){if(run?.shift===m.shift)runs.delete(peer);return {};}
  const retryServe=op==='serve'&&run?.shift===m.shift&&run.ticket?.id===m.ticket&&run.ticket.retryDish===m.dish;
  if(!retryServe&&!atCounter(peer,now))return no('Return to the Cafe prep station.',true);
  if(op==='start'){
   if(run?.shift!==m.shift)runs.set(peer,fresh(m.shift,now));
   else if(run.pausedAt!==undefined){
    const elapsed=now-run.pausedAt;
    if(run.ticket&&!run.ticket.closed)run.ticket.until+=elapsed;
    run.cookAt+=elapsed;
    if(run.soupAt!==null)run.soupAt+=elapsed;
    delete run.pausedAt;
   }
   return {};
  }
  if(run?.shift!==m.shift)return no('Clock out and start a new Cafe shift.');
  if(op==='pause'){run.pausedAt??=now;return {silent:true};}
  if(run.pausedAt!==undefined&&!retryServe)return no('Return to the Cafe prep station.',true);
  const ticket=run.ticket;
  if(op==='prep'){
   if(typeof m.source!=='string'||typeof m.target!=='string'||!drop(run,m.source+':'+m.target,now))
    return no('The kitchen got out of sync. Start a fresh shift.');
   return {silent:true};
  }
  if(op==='order'){
   if(ticket?.id===m.ticket)return {kind:ticket.kind,remainingMs:Math.max(0,ticket.until-now)};
   if(receipts.some(r=>r.ticket===m.ticket)||now<run.readyAt||
    (ticket&&!ticket.closed&&now<ticket.until+3000))return no('The next Cafe order is not ready.',true);
   const kind=nextDish(run,pick), duration=kind===COMBO?52000:38000;
   run.ticket={id:m.ticket,kind,until:now+duration,delivered:0,closed:false};
   return {kind,remainingMs:duration};
  }
  const dish=m.dish;
  if(!ticket||ticket.id!==m.ticket||![TOAST,SOUP,LEMONADE].includes(dish)||!(ticket.kind&dish))
   return no('That dish does not belong to this order.');
  if(ticket.delivered&dish)return {earned:0,complete:ticket.closed};
  if(!retryServe&&now>ticket.until+3000)return no('That customer already left. No Stars awarded.');
  if((dish===TOAST&&run.toast!==6)||(dish===SOUP&&!run.bowl)||(dish===LEMONADE&&!run.glass))
   return no('Finish preparing the dish before serving.');
  const complete=(ticket.delivered|dish)===ticket.kind;
  let earned=0;
  if(complete){
   const before=p.stars, old=p.cafeReceipts;
   earned=Math.min(ticket.kind===COMBO?3:2,Number.MAX_SAFE_INTEGER-before);
   p.stars=before+earned;
   p.cafeReceipts=[...receipts.slice(-31),{shift:m.shift,ticket:m.ticket,dish,earned}];
   try{store.save();}
   catch{
    let committed=false;
    try{
     const saved=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[p.username];
     committed=saved?.stars===p.stars&&saved.cafeReceipts?.some(r=>r.shift===m.shift&&r.ticket===m.ticket);
    }catch{}
    if(!committed){
     p.stars=before;
     if(old===undefined)delete p.cafeReceipts;else p.cafeReceipts=old;
     ticket.retryDish=dish;
     return no('Could not save your Stars. Please retry.',true);
    }
   }
   ticket.closed=true;
   run.readyAt=now+1500;
  }
  if(dish===TOAST)run.toast=0;
  if(dish===SOUP)run.bowl=false;
  if(dish===LEMONADE)run.glass=false;
  ticket.delivered|=dish;
  return {earned,complete};
 }
 return {apply};
}
