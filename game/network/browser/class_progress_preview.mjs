// Keep the old progress fields and receipt acknowledgements for older tabs.
// New class payments are refused by the store, without touching the wallet.
const fields=['type','action','operation','course','amount','tier','paid','requestId'];
const validId=id=>typeof id==='string'&&/^[A-Za-z0-9_-]{8,64}$/.test(id);
export function createPreviewClasses(store,{classTiers,workDefinitions,workReward}){
 const courses=Object.keys(workDefinitions);
 const snapshot=p=>Object.fromEntries(courses.map(course=>{
  const {tier,paid}=p.classes[course];
  return [course,{tier,paid,reward:workReward(course,p.classes)}];
 }));
 function apply(peer,m){
  if(m.operation!=='pay'||Object.keys(m).length!==fields.length||!fields.every(k=>Object.hasOwn(m,k))
   ||!courses.includes(m.course)||!validId(m.requestId)||!Number.isSafeInteger(m.amount)||m.amount<1||m.amount>200
   ||!Number.isInteger(m.tier)||m.tier<0||m.tier>=classTiers.length||!Number.isInteger(m.paid)||m.paid<0
   ||m.paid>=classTiers[m.tier].cost)return {error:'Choose a valid class payment receipt.'};
  const error=store.takeClass(peer.profile,{name:m.course,amount:m.amount,requestId:m.requestId});
  return error?{error}:{text:'That payment was already saved.'};
 }
 return {snapshot,apply};
}
