// SPDX-License-Identifier: MIT
import {createServer} from 'node:http';
import {randomBytes} from 'node:crypto';
import {once} from 'node:events';
import {spawn} from 'node:child_process';
import {readFile,stat,rename,mkdtemp,rmdir} from 'node:fs/promises';
import {homedir} from 'node:os';
import {join,resolve} from 'node:path';
import {install,manage,recoverOwner,recoveryReady} from './manager.mjs';
import {migrate} from './migrate.mjs';
import {check,digest,archiveName} from './releases.mjs';

const source=import.meta.dirname;
const home=resolve(process.env.WILLOWBROOK_HOME||join(homedir(),'Willowbrook Family'));
try{process.loadEnvFile(join(home,'server.env'));}catch(e){if(e.code!=='ENOENT')throw e;}
const origin=process.env.WILLOWBROOK_HTTPS_ORIGIN||null;
const port=Number(process.env.WILLOWBROOK_PORT||24863);
const desk=(origin||'http://127.0.0.1:'+port)+'/parent.html';
if(!Number.isInteger(port)||port<1024||port>65535)throw Error('Invalid server port');
if(process.platform!=='win32')process.umask(0o077);
function browse(url){
 console.log('Open on this computer: '+url);
 if(process.env.WILLOWBROOK_NO_BROWSER||origin)return;
 const [cmd,...args]=process.platform==='win32'?['rundll32.exe','url.dll,FileProtocolHandler']:
  [process.platform==='darwin'?'open':'xdg-open'];
 spawn(cmd,[url],{stdio:'ignore',windowsHide:true}).on('error',()=>{});
}
async function start(){
 const server=await manage({home,port,origin,verifyOnStart:process.argv[2]==='--verify-start',source:process.env.WILLOWBROOK_UPDATE_FOLDER||undefined});
 for(const signal of ['SIGINT','SIGTERM'])process.once(signal,async()=>{await server.close();process.exit();});
 console.log('Willowbrook is ready. Keep this window open while playing.');
 return server;
}
async function setup(recover=false){
 const token=randomBytes(24).toString('hex');
 const page=(await readFile(join(source,'setup.html'),'utf8')).replace('data-mode="setup"',recover?'data-mode="recover"':'data-mode="setup"');
 const key=await readFile(join(source,'publisher.pem'));
 let busy=false;
 const wizard=createServer(async(req,res)=>{
  res.setHeader('Cache-Control','no-store');
  res.setHeader('Referrer-Policy','no-referrer');
  res.setHeader('Content-Security-Policy',"default-src 'none'; img-src 'self'; font-src 'self'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'");
  if(req.headers.host!==host)return res.writeHead(404).end();
  if(recover&&req.method==='GET'&&req.url==='/ready'&&req.headers['x-setup']===token){
   try{return res.writeHead(200,{'Content-Type':'application/json'}).end(JSON.stringify({ready:!busy&&recoveryReady(home)}));}
   catch{return res.writeHead(503).end();}
  }
  if(req.method==='GET'&&['/town.webp','/fredoka-latin-wght-normal.woff2'].includes(req.url)){
   const asset=await readFile(join(source,req.url.slice(1))).catch(()=>null);
   if(!asset)return res.writeHead(404).end();
   return res.writeHead(200,{'Content-Type':req.url==='/town.webp'?'image/webp':'font/woff2'}).end(asset);
  }
  if(req.url!=='/')return res.writeHead(404).end();
  if(req.method==='GET')return res.writeHead(200,{'Content-Type':'text/html; charset=utf-8'}).end(page);
  if(req.method!=='POST'||req.headers.origin!=='http://'+host||req.headers['x-setup']!==token||
     req.headers['content-type']!=='application/json'||busy)return res.writeHead(403).end();
  busy=true;
  let installed=false;
  try{
   let text='';
   req.setEncoding('utf8');
   for await(const chunk of req){text+=chunk;if(text.length>1024)throw Error();}
   const {password}=JSON.parse(text);
   if(typeof password!=='string'||password.length<10||password.length>100)throw Error();
   if(recover){
    await recoverOwner(home,password);
    installed=true;
   }else{
    const temp=await mkdtemp(home+'-setup-');
    const dest=join(temp,'family');
    await install({home:dest,source,key,username:'family_owner',password});
    await rename(dest,home);
    installed=true;
    await rmdir(temp);
   }
   await start();
   res.writeHead(200,{'Content-Type':'application/json'}).end(JSON.stringify({desk}));
   wizard.close();
  }catch(e){
   console.error('Setup stopped:',e.code??e.name);
   if(e.code==='HOUSEHOLD_BUSY'&&recover&&!installed){
    busy=false;
    return res.writeHead(409).end();
   }
   res.writeHead(500).end(installed?'Saved. Restart Willowbrook after checking the server port.':recover?'Password unchanged. Check available disk space and the recovery window for errors.':'Setup could not finish. Check your download and available disk space.');
   if(installed)wizard.close();else busy=false;
  }
 });
 wizard.listen(0,'127.0.0.1');
 const expiry=setTimeout(()=>{wizard.close();wizard.closeAllConnections();},10*60*1000);
 wizard.once('close',()=>clearTimeout(expiry));
 await once(wizard,'listening');
 const host='127.0.0.1:'+wizard.address().port;
 if(process.env.SSH_CONNECTION){
  const p=wizard.address().port;
  console.log('On your own computer, forward setup and the Desk using your usual SSH login:');
  console.log('ssh -N -L '+p+':127.0.0.1:'+p+' -L '+port+':127.0.0.1:'+port+' user@server');
 }
 browse('http://'+host+'/#'+token);
}
const existing=await stat(home).catch(e=>{if(e.code!=='ENOENT')throw e;});
const [mode,from,settings]=process.argv.slice(2);
if(mode==='--check-vps'){
 const meta=await check(await readFile(join(source,'publisher.pem')),source);
 if(meta.paintball!==meta.revision||await digest(join(source,archiveName))!==meta.sha256)
  throw Error('Use a signed VPS release with verified multiplayer Paintball.');
 console.log('Verified signed VPS package for '+meta.revision);
}else if(mode==='--migrate'||mode==='--init-owner'){
 if(existing||!process.env.WILLOWBROOK_HOME)throw Error('Set WILLOWBROOK_HOME to a new household directory.');
 const key=await readFile(join(source,'publisher.pem'));
 if(mode==='--migrate'){
  if(!from||!settings||process.argv.length!==5)throw Error('Use --migrate SAVES SERVER_ENV');
  const server=await migrate({home,from,settings,source,key});
  await server.close();
  console.log('Copy verified. Start the managed server with this same WILLOWBROOK_HOME. Keep the old service stopped.');
 }else{
  if(process.stdin.isTTY||from)throw Error('Use the VPS setup prompt.');
  let input='';
  process.stdin.setEncoding('utf8');
  for await(const chunk of process.stdin){input+=chunk;if(input.length>101)throw Error('Invalid password length');}
  const password=input.replace(/\n$/,'');
  if(password.length<10||password.length>100||/[\r\n]/.test(password))throw Error('Invalid owner password');
  const temp=await mkdtemp(home+'-setup-');
  const dest=join(temp,'family');
  await install({home:dest,key,source,username:'family_owner',password});
  await rename(dest,home);
  await rmdir(temp);
 }
}else if(mode==='--verify-start'&&(!existing||!origin)){
 throw Error('Expected an installed household with a public HTTPS origin.');
}else if(mode&&mode!=='--recover'&&mode!=='--verify-start'){
 throw Error('Unknown launcher option');
}else if(mode==='--recover'){
 if(!existing)throw Error('No managed household found. Start Willowbrook first.');
 await setup(true);
}else if(existing){
 try{await start();browse(desk);}
 catch(e){
  if(e.code!=='HOUSEHOLD_BUSY')throw e;
  // Another launcher holds the household lock. Never take it over or start a second writer.
  const health=await fetch(new URL('/health',desk),{redirect:'error',signal:AbortSignal.timeout(2500)})
   .then(r=>r.ok?r.json():null).catch(()=>null);
  if(health?.ok===true&&health.scope==='loopback'){
   console.log('Willowbrook is already running. Opening the Parent Desk. Keep the original window open.');
   browse(desk);
  }else{
   console.error('Another Willowbrook window is using this household. Wait for it to finish starting or updating, then try again.');
   process.exitCode=1;
  }
 }
}
else await setup();
