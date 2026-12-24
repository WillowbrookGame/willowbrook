// SPDX-License-Identifier: MIT
import assert from 'node:assert/strict';
import {randomBytes} from 'node:crypto';
import {setTimeout as wait} from 'node:timers/promises';

// Use real game requests so the save assertions do not pass on a new wallet.
export async function earnAndPaint(ws){
 const send=m=>ws.send(JSON.stringify(m));
 const id=()=>randomBytes(12).toString('hex');
 const move=(zone,x,z)=>send({type:'move',zone,x,z,y:0,yaw:0,moving:false,grounded:true});
 const request=packet=>new Promise((resolve,reject)=>{
  const timer=setTimeout(()=>{ws.off('message',reply);reject(Error('Missing '+packet.action+' reply'));},5000);
  function reply(frame){
   const m=JSON.parse(frame);
   if(m.type!=='progress'||m.action!==packet.action)return;
   clearTimeout(timer);ws.off('message',reply);
   if(!m.ok)return reject(Error(m.error||m.text||'Request failed'));
   resolve(m);
  }
  ws.on('message',reply);
  send({type:'progress',...packet});
 });
 let stars=0;
 {
  const shift=id(),ticket=id();
  function cafe(operation,data={}){
   move('cafe',-5.45,-4.57);
   return request({action:'cafe',operation,shift,...data});
  }
  await cafe('start');
  const {kind}=await cafe('order',{ticket});
  function prep(source,target){
   move('cafe',-5.45,-4.57);
   send({type:'progress',action:'cafe',operation:'prep',shift,source,target});
  }
  if(kind&2)prep('tomatoes','pot');
  if(kind&1){
   prep('butter','board');prep('cheese','board');prep('lid','board');prep('sandwich','skillet');
   await wait(3500);prep('spatula','skillet');await wait(2900);prep('sandwich','plate');
  }else if(kind===2)await wait(5600);
  if(kind&2)prep('ladle','soup_bowl');
  if(kind===4)prep('pitcher','glass');
  for(const dish of [1,2,4])if(kind&dish)stars=(await cafe('serve',{ticket,dish})).stars;
  await wait(250);
 }
 assert(stars>=2);
 move('town',0,0);
 const painted=await request({action:'housing',operation:'paint',plot:0,paint:'sage',requestId:id()});
 assert.equal(painted.home.paint,'sage');
 assert.equal(painted.stars,stars);
 return stars;
}
