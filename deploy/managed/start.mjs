// SPDX-License-Identifier: MIT
import {createServer} from 'node:http';
import {randomBytes} from 'node:crypto';
import {once} from 'node:events';
import {spawn} from 'node:child_process';
import {readFile,stat,rename,mkdtemp,rmdir} from 'node:fs/promises';
import {homedir} from 'node:os';
import {join,resolve} from 'node:path';
import {install,manage} from './manager.mjs';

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
 const server=await manage({home,port,origin,source:process.env.WILLOWBROOK_UPDATE_FOLDER||undefined});
 for(const signal of ['SIGINT','SIGTERM'])process.once(signal,async()=>{await server.close();process.exit();});
 console.log('Willowbrook is ready. Keep this window open while playing.');
 return server;
}
async function setup(){
 const token=randomBytes(24).toString('hex');
 const page=await readFile(join(source,'setup.html'));
 const key=await readFile(join(source,'publisher.pem'));
 let busy=false;
 const wizard=createServer(async(req,res)=>{
  res.setHeader('Cache-Control','no-store');
  res.setHeader('Referrer-Policy','no-referrer');
  res.setHeader('Content-Security-Policy',"default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'");
  if(req.headers.host!==host||req.url!=='/')return res.writeHead(404).end();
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
   const temp=await mkdtemp(home+'-setup-');
   const dest=join(temp,'family');
   await install({home:dest,source,key,username:'family_owner',password});
   await rename(dest,home);
   installed=true;
   await rmdir(temp);
   await start();
   res.writeHead(200,{'Content-Type':'application/json'}).end(JSON.stringify({desk}));
   wizard.close();
  }catch(e){
   console.error('Setup stopped:',e.code??e.name);
   res.writeHead(500).end(installed?'Setup finished. Close this window and restart Willowbrook after checking the server port.':'Setup could not finish. Check your download and available disk space.');
   if(installed)wizard.close();else busy=false;
  }
 });
 wizard.listen(0,'127.0.0.1');
 await once(wizard,'listening');
 const host='127.0.0.1:'+wizard.address().port;
 browse('http://'+host+'/#'+token);
}
const existing=await stat(home).catch(e=>{if(e.code!=='ENOENT')throw e;});
if(existing){await start();browse(desk);}
else await setup();
