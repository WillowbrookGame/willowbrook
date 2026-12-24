// SPDX-License-Identifier: MIT
import {createHmac,randomBytes} from 'node:crypto';
import {isAbsolute} from 'node:path';
import {openSync,closeSync,fstatSync,readSync} from 'node:fs';

const idPattern=/^[a-z0-9_-]{3,20}$/;
const empty=()=>new Map();
const leaseMs=20000;
const MAX=8192;

// Both launchers use the same operator-owned settings. A mounted secret
// takes precedence, and a missing or invalid file never falls back.
export function voiceConfigFromEnv(file,env=process.env){
 if(!file||!isAbsolute(file))return null;
 let secret=env.WILLOWBROOK_VOICE_SECRET;
 const secretFile=env.WILLOWBROOK_VOICE_SECRET_FILE;
 if(secretFile){
  if(!isAbsolute(secretFile))return null;
  let fd;
  try{
   fd=openSync(secretFile,'r');
   const st=fstatSync(fd);
   if(!st.isFile()||st.size>4096)return null;
   const buf=Buffer.alloc(4097);
   const n=readSync(fd,buf,0,buf.length,0);
   if(n>4096)return null;
   secret=buf.subarray(0,n).toString('utf8').trim();
   if(secret.length<32)return null;
  }catch{return null;}
  finally{if(fd!==undefined)closeSync(fd);}
 }
 return {file,url:env.WILLOWBROOK_VOICE_URL,key:env.WILLOWBROOK_VOICE_KEY,secret};
}

const off=()=>({allowed:empty(),deskRoom:null});
export function readVoicePolicy(file){return readPolicy(file).allowed;}
// During an update, distinguish a deliberate switch-off from an unreadable
// or invalid policy. Runtime voice still defaults to off in either case.
export function voicePolicyStatus(file){
 const policy=readPolicy(file);
 if(policy.enabled===undefined)throw Error('Check the family voice policy.');
 return policy.enabled;
}
function readPolicy(file){
 if(!file||!isAbsolute(file))return off();
 let fd;
 try{
  fd=openSync(file,'r');
  const stat=fstatSync(fd);
  if(!stat.isFile()||stat.size>MAX)return off();
  const buf=Buffer.alloc(MAX+1);
  const n=readSync(fd,buf,0,buf.length,0);
  if(n>MAX)return off();
  const cfg=JSON.parse(buf.subarray(0,n).toString('utf8'));
  if(cfg?.version===1&&cfg.enabled===false)return {...off(),enabled:false};
  if(cfg?.enabled!==true||cfg.version!==1||!cfg.rooms||typeof cfg.rooms!=='object'||Array.isArray(cfg.rooms))return off();
  const deskRoom=cfg.deskRoom;
  if(deskRoom!==undefined&&(typeof deskRoom!=='string'||!idPattern.test(deskRoom)))return off();
  const rows=Object.entries(cfg.rooms);
  if(rows.length>16)return off();
  const allowed=new Map();
  for(const [room,members] of rows){
   if(!idPattern.test(room)||!Array.isArray(members)||members.length>16)return off();
   for(const user of members){
    if(typeof user!=='string'||!idPattern.test(user)||allowed.has(user))return off();
    allowed.set(user,room);
   }
  }
  return {allowed,deskRoom:deskRoom??null,enabled:true};
 }catch{return off();}
 finally{if(fd!==undefined)closeSync(fd);}
}

function signer(key,secret,subject,video,clock,ttl,name){
 const now=Math.floor(clock()/1000);
 const encode=value=>Buffer.from(JSON.stringify(value)).toString('base64url');
 const body=encode({alg:'HS256',typ:'JWT'})+'.'+encode({iss:key,sub:subject,nbf:now-2,exp:now+ttl,video,...(name?{name}:{})});
 return body+'.'+createHmac('sha256',secret).update(body).digest('base64url');
}

export function createFamilyVoice({config,admitted,send,deskState=null,clock=Date.now,fetcher=fetch}){
 let allowed=empty(),lastRead=-Infinity,deskRoom=null;
 const active=new Map();
 const epoch=randomBytes(12).toString('hex');
 // LiveKit reconnect credentials are scoped to a room. Move the remaining
 // members to a fresh room whenever anyone loses access to the old one.
 const generations=new Map();
 let url=null;
 const {file,key,secret}=config??{};
 try{
  const parsed=new URL(config?.url);
  const local=parsed.protocol==='ws:'&&['127.0.0.1','localhost'].includes(parsed.hostname);
  if((parsed.protocol==='wss:'||local)&&!parsed.username&&!parsed.password&&parsed.origin===config.url&&
    typeof key==='string'&&/^[A-Za-z0-9_-]{3,128}$/.test(key)&&typeof secret==='string'&&secret.length>=32&&isAbsolute(file))url=parsed;
 }catch{}
 const hash=(value)=>createHmac('sha256',secret).update(value).digest('hex').slice(0,28);
 const groupFor=perm=>perm.household.startsWith('owner:')?deskRoom:'desk:'+perm.household;
 function refresh(force=false){
  if(url&&(force||clock()-lastRead>=1000)){
   lastRead=clock();
   const policy=readPolicy(file),next=policy.allowed;
   deskRoom=deskState?policy.deskRoom:null;
   const state=deskState?.(),children=state?.familyDesk?.children??{},profiles=state?.profiles??{};
   // Old pilot entries remain where the operator assigned them unless
   // explicitly turned off. Disabled/reset players lose access entirely.
   for(const p of Object.values(profiles)){
    const row=children[String(p.id)];
    if(p.disabled||p.mustChangePassword||row?.voiceEnabled===false)next.delete(p.username);
   }
   if(deskRoom){
    const counts=new Map();
    for(const room of next.values())counts.set(room,(counts.get(room)??0)+1);
    for(const p of Object.values(profiles)){
     const row=children[String(p.id)];
     if(!row||row.voiceEnabled!==true||p.disabled||p.mustChangePassword||next.has(p.username))continue;
     const group=groupFor(row),count=counts.get(group)??0;
     if(count>=16)continue;
     next.set(p.username,group);
     counts.set(group,count+1);
    }
   }
   for(const [user,group] of allowed){
    if(next.get(user)!==group)generations.delete(group);
   }
   for(const group of new Set(next.values())){
    if(!generations.has(group))generations.set(group,randomBytes(12).toString('hex'));
   }
   allowed=next;
  }
 }
 function roomFor(p){
  if(!url||!admitted(p))return null;
  refresh();
  const group=allowed.get(p.profile.username);
  return group?'family-'+hash(epoch+':'+group+':'+generations.get(group)):null;
 }
 async function remove(lease){
  const target=new URL('/twirp/livekit.RoomService/RemoveParticipant',url.href);
  target.protocol=url.protocol==='wss:'?'https:':'http:';
  try{
   // Retry briefly if the client is still establishing the media session.
   for(const attempt of [0,1]){
    const token=signer(key,secret,'willowbrook-voice',{roomAdmin:true,room:lease.room},clock,20);
    const result=await fetcher(target,{method:'POST',redirect:'error',signal:AbortSignal.timeout(3000),
      headers:{authorization:'Bearer '+token,'content-type':'application/json'},
      body:JSON.stringify({room:lease.room,identity:lease.identity})});
    if(result.ok){await result.body?.cancel();return;}
    await result.body?.cancel();
    if(!attempt)await new Promise(resolve=>setTimeout(resolve,450));
   }
  }catch{} // Browser also fails closed when the game lease is lost.
 }
 function leave(p,message){
  const lease=active.get(p);
  if(lease){
   active.delete(p);
   void remove(lease);
  }
  if(message)send(p,{type:'voice',action:'stop',text:message});
 }
 function handle(p,m){
  if(!admitted(p)||Object.keys(m).length!==2)return;
  if(m.action==='leave'){leave(p);return;}
  const room=roomFor(p),lease=active.get(p);
  if(!room){
   leave(p,'Voice is not available for this account.');
   return;
  }
  if(m.action==='keep'){
   if(!lease||lease.room!==room){leave(p,'Voice ended. You can join again.');return;}
   lease.expires=clock()+leaseMs;
   send(p,{type:'voice',action:'ok'});
   return;
  }
  if(m.action!=='join')return;
  if(clock()-(p.voiceJoinedAt??-Infinity)<2000){send(p,{type:'voice',action:'stop',text:'Wait a moment, then try again.'});return;}
  p.voiceJoinedAt=clock();
  leave(p);
  const identity='player-'+hash(epoch+':'+p.profile.id+':'+randomBytes(12).toString('hex'));
  const name=String(p.profile.username).slice(0,20);
  const video={roomJoin:true,room,canSubscribe:true,canPublish:true,canPublishData:false,canPublishSources:['microphone']};
  const token=signer(key,secret,identity,video,clock,45,name);
  active.set(p,{identity,room,expires:clock()+leaseMs});
  send(p,{type:'voice',action:'credential',url:url.origin,token});
 }
 function deskView(p,perm){
  refresh();
  if(!deskRoom)return {};
  const effective=allowed.has(p.username);
  return {voiceEnabled:effective,voiceCanEnable:!p.disabled&&!p.mustChangePassword&&
    (effective||[...allowed.values()].filter(v=>v===groupFor(perm)).length<16)};
 }
 function tick(peers,force=false){
  if(!url)return;
  refresh(force);
  for(const p of peers){
   const room=roomFor(p), available=!!room, lease=active.get(p);
   if(lease&&(lease.room!==room||clock()>=lease.expires))leave(p,'Voice ended. Your game is still connected.');
   if(available!==(p.voiceAvailable===true)){
    p.voiceAvailable=available;
    send(p,{type:'voice',action:'availability',available});
   }
  }
 }
 return {available:p=>!!roomFor(p),handle,leave,tick,deskView};
}
