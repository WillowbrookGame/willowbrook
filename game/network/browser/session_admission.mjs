// SPDX-License-Identifier: MIT
import {createHash} from 'node:crypto';

// The bundled store indexes sessions by digest. Only reuse the key of the
// last token for this peer. Every authorization decision reads live state.
export function sessionAdmission(store,bundled){
 const keys=new WeakMap();
 return peer=>{
  const {profile,session}=peer;
  if(!profile||profile.disabled||profile.mustChangePassword||typeof session!=='string')return false;
  if(!bundled)return store.auth({type:'resume',session}).profile===profile;
  let entry=keys.get(peer);
  if(entry?.session!==session){
   entry={session,key:createHash('sha256').update(session).digest('hex')};
   keys.set(peer,entry);
  }
  const lease=store.state.sessions?.[entry.key];
  return lease?.id===profile.id&&lease.until>=Date.now()&&
   Object.hasOwn(store.state.profiles,profile.username)&&store.state.profiles[profile.username]===profile;
 };
}
