import {readFileSync} from 'node:fs';

const CART=[-2.8,4.15], CASES=[[-3.8,-6.3],[3.8,-6.3]];
const PATTERNS=[[0,1,0],[1,0,1],[0,0,1],[1,1,0]];
// Kept in room-local coordinates, as in the 3D station.
const ready=(peer,now)=>peer.zone==='library'&&peer.grounded===true&&!peer.rest&&
 [peer.x,peer.y,peer.z,peer.updated].every(Number.isFinite)&&now>=peer.updated&&now-peer.updated<=1800&&Math.abs(peer.y)<.75;
const near=(peer,x,z,r)=>Math.hypot(peer.x-x,peer.z-z)<r;
export function createLibraryProgress(store,workReward){
 return {apply(peer,m,now){
  const p=peer.profile, pick=m.operation==='pick';
  const expected=['type','action','operation','request','index','pattern',...(pick?[]:['shelf'])];
  if(!p||!['pick','shelve'].includes(m.operation)||typeof m.request!=='string'||!(/^[a-f0-9]{24}$/).test(m.request)||
     !Number.isInteger(m.index)||m.index<0||m.index>2||!Number.isInteger(m.pattern)||m.pattern<0||m.pattern>=PATTERNS.length||
     (!pick&&(!Number.isInteger(m.shelf)||m.shelf<0||m.shelf>=CASES.length))||
     Object.keys(m).some(k=>!expected.includes(k)))return {error:'Invalid book request.'};
  const kind=PATTERNS[m.pattern][m.index];
  const receipts=p.libraryReceipts??[];
  const paid=receipts.find(r=>r.request===m.request);
  if(paid){
   if(!pick&&m.index===2&&m.pattern===paid.pattern&&m.shelf===kind)return {earned:paid.earned,complete:true};
   return {error:'That cart has already been sorted.'};
  }
  if(!p.jobMembership.includes('library'))return {error:'Talk to the librarian first.'};
  if(p.work.name!==null||p.job.stage!=='none'||p.starter.run)return {error:'Finish your current activity first.'};
  const old=p.libraryCart, prior=old?.request===m.request?old:null;
  if(prior&&prior.pattern!==m.pattern)return {error:'That book is from another cart.'};
  const ordinal=m.index*2+(pick?0:1);
  if(!pick&&m.shelf!==kind)return {error:'That book belongs on another shelf.'};
  if(prior&&prior.step===ordinal+1)return {earned:0,complete:false};
  if(!ready(peer,now)) return {error:'Stand by the cart or shelf and try again.'};
  if(pick&&!near(peer,...CART,1.75))return {error:'Stand by the return cart.'};
  if(!pick){
   const [x,z]=CASES[kind];
   if(peer.z<=z+.50||!near(peer,x,z+1.72,1.50))return {error:'Stand in front of the matching shelf.'};
  }
  if((prior?.step??0)!==ordinal)return {error:'Pick up and shelve one book at a time.'};
  if(prior&&now-prior.at<300)return {error:'Finish placing the last book first.'};
  const complete=ordinal===5;
  const stars=p.stars, previousAt=p.work.completed.library, prevReceipts=p.libraryReceipts;
  const earned=complete?Math.min(workReward('library',p.classes),Number.MAX_SAFE_INTEGER-stars):0;
  if(complete){
   p.stars+=earned;
   p.work.completed.library=now;
   p.libraryReceipts=[...receipts,{request:m.request,pattern:m.pattern,earned}];
   delete p.libraryCart;
  }else p.libraryCart={request:m.request,pattern:m.pattern,step:ordinal+1,at:now};
  try{store.save();}
  catch{
   try{
    const saved=JSON.parse(readFileSync(store.accountFile,'utf8')).profiles[p.username];
    if(complete?saved?.stars===p.stars&&saved.libraryReceipts?.some(row=>row.request===m.request&&row.earned===earned)
      :saved?.libraryCart?.request===m.request&&saved.libraryCart.step===ordinal+1)return {earned,complete};
   }catch{}
   p.stars=stars;
   if(previousAt===undefined)delete p.work.completed.library;else p.work.completed.library=previousAt;
   if(old===undefined)delete p.libraryCart;else p.libraryCart=old;
   if(prevReceipts===undefined)delete p.libraryReceipts;else p.libraryReceipts=prevReceipts;
   return {error:'Could not save the book. Try that step again.'};
  }
  return {earned,complete};
 }};
}
