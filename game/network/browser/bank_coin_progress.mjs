import {readFileSync} from 'node:fs';

const rules=JSON.parse(readFileSync(new URL('../../bank/coin_rounds.json',import.meta.url),'utf8'));
const validId=s=>typeof s==='string'&&/^[a-f0-9]{24}$/.test(s);
const nearCounter=(p,now)=>p.zone==='bank'&&p.grounded===true&&!p.rest&&
 [p.x,p.y,p.z,p.updated].every(Number.isFinite)&&now>=p.updated&&now-p.updated<=1800&&
 p.z>3.72&&Math.hypot(p.x+3,p.y-.03,p.z-4.4)<1.39;

export function createBankCoinProgress(store,workReward){
 return {apply(peer,m,now){
  const p=peer.profile;
  if(!p||m.operation!=='finish'||!validId(m.request)||!Number.isInteger(m.round)||m.round<0||m.round>=rules.receipts.length||
     Object.keys(m).some(key=>!['type','action','operation','request','round','sort','cash'].includes(key)))
   return {error:'Invalid Bank counter request.'};
  const receipt=rules.receipts[m.round],pattern=rules.patterns[m.round];
  if(!Array.isArray(m.sort)||m.sort.length!==pattern.length||
     !m.sort.every((tray,i)=>tray===pattern[i]))return {error:'Sort all six coins first.'};
  if(!Array.isArray(m.cash)||m.cash.length!==rules.values.length||
     m.cash.some(n=>!Number.isSafeInteger(n)||n<0||n>receipt[1]))
   return {error:'Choose coins or bills from the drawer.'};
  const given=m.cash.reduce((total,n,i)=>total+n*rules.values[i],0),due=receipt[1]-receipt[0];
  if(given!==due)return {error:given<due?'That’s not enough. Try again.':'That’s too much. Try again.'};
  const old=p.bankCoinReceipts;
  const receipts=Array.isArray(old)?old:[];
  const prior=receipts.find(r=>r.request===m.request);
  if(prior)return prior.round===m.round?{earned:prior.earned,complete:true}:{error:'Use a new request for the next customer.'};
  if(!p.jobMembership.includes('bank'))return {error:'Talk to the teller to get hired.'};
  if(!nearCounter(peer,now))return {error:'Stand at the coin counter.'};
  if(p.work.name!==null||p.job.stage!=='none'||p.starter.run)return {error:'Finish your current activity first.'};
  const before=p.stars,previousAt=p.work.completed.bank;
  const earned=Math.min(workReward('bank',p.classes),Number.MAX_SAFE_INTEGER-before);
  p.stars+=earned;
  p.work.completed.bank=now;
  p.bankCoinReceipts=[...receipts,{request:m.request,round:m.round,earned}];
  try{store.save();}
  catch{
   try{
    const saved=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[p.username];
    if(saved?.stars===p.stars&&saved.bankCoinReceipts?.some(r=>r.request===m.request&&r.earned===earned))return {earned,complete:true};
   }catch{}
   p.stars=before;
   if(previousAt===undefined)delete p.work.completed.bank;else p.work.completed.bank=previousAt;
   if(old===undefined)delete p.bankCoinReceipts;else p.bankCoinReceipts=old;
   return {error:'Could not save. Give back the same change to retry.'};
  }
  return {earned,complete:true};
 }};
}
