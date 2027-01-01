// Two real desktop processes, one throwaway loopback server.
import {mkdtemp,rm,mkdir,writeFile,readFile} from 'node:fs/promises';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {spawn} from 'node:child_process';
import {startLocalServer} from '../../game/network/browser/server.mjs';
import {mainland} from '../mainland_m3a/land.mjs';

const [engine,project,out,label,...only]=process.argv.slice(2);
const m5=['lesson','ride','surface'].find(name=>only.includes(name));
const park=!!m5||only.includes("park");
const data=join(out,'data');
const run=join(out,label);
await mkdir(run,{recursive:true});
const sync=await mkdtemp(join(run,'barriers-'));
const accountsDir=await mkdtemp(join(tmpdir(),'mainland-pair-'));
const seedAccounts=[0,1].map(i=>({username:'field_qa_'+i,password:'temporary field pair '+i}));
let host;
async function player(i,mode=m5){
 const fallback=mode==='fallback';
 const log=join(run,fallback?'fallback.log':'p'+i+'.log');
 // Godot processes must never write the same shader cache at startup.
 const home=join(out,'profile',label,'client'+i);
 await mkdir(home,{recursive:true});
 const video=label.startsWith('render')?['--rendering-method','gl_compatibility','--windowed','--resolution','1024x576','--disable-vsync']:['--headless'];
 const proc=spawn(engine,[...video,'--audio-driver','Dummy','--max-fps','90','--path',project,'--log-file',log,
  '--script',mode?'res://tools/mainland_m5/'+mode+'.gd':park?'res://tools/mainland_m4/pair.gd':'res://tools/mainland_m3c/pair.gd','--',...(park&&!fallback?['--mainland-park']:[]),'--town-stream','--shared-world','--airfield-stream','--woods-full','--ferry-stream','--cedar-grove','--maple-hollow',
  '--mainland-dir='+data,'--sync='+sync,'--port='+host.address.port,'--actor='+i,'--only='+(mode||only.join(','))],
  {windowsHide:true,env:{...process.env,APPDATA:home,LOCALAPPDATA:home},timeout:m5==="ride"?330000:235000,stdio:['ignore','pipe','pipe']});
 let raw='';
 for(const pipe of [proc.stdout,proc.stderr])pipe.on('data',chunk=>{if(raw.length<300000)raw+=chunk;});
 const code=await new Promise((resolve,reject)=>{proc.once('exit',resolve);proc.once('error',reject);});
 await writeFile(log+'.stdout',raw);
 const result=await readFile(log,'utf8');
 console.log('player',i,code,result.split('\n').filter(s=>/^(FAIL|ERROR|SCRIPT|Done)/.test(s)).slice(0,8));
 if(code!==0||/ERROR|SCRIPT|FAIL/.test(result)||!result.includes('Done 0'))process.exitCode=1;
}
try{
 host=await startLocalServer({port:0,accountsDir,seedAccounts,mainland:mainland(data,{park}),enableHomeVisits:true,enableNeighborhoods:true});
 if(m5==='lesson'||m5==='surface')await player(0);
 else await Promise.all([player(0),player(1)]);
 if(m5==='lesson'&&!process.exitCode){
  await host.close();
  host=null;
  host=await startLocalServer({port:0,accountsDir,enableHomeVisits:true,enableNeighborhoods:true});
  await player(0,'fallback');
 }
}finally{
 if(host)await host.close();
 await rm(accountsDir,{recursive:true,force:true});
}
