// SPDX-License-Identifier: MIT
// Run on the target OS with the official Node 24 runtime and its matching LICENSE.
import {execFileSync} from 'node:child_process';
import {createReadStream,createWriteStream} from 'node:fs';
import {pipeline} from 'node:stream/promises';
import {mkdtemp,copyFile,rm,chmod,stat,constants,readFile} from 'node:fs/promises';
import {join,resolve,dirname} from 'node:path';
import {archiveName,manifestName,digest} from './releases.mjs';

const [release,license,file,linuxNode]=process.argv.slice(2);
const windows=process.platform==='win32'&&!linuxNode;
if(!file||!(windows?file.endsWith('.zip'):/\.(tar\.gz|run)$/.test(file))||!process.version.startsWith('v24.'))
 throw Error('Use Node 24 and pass the signed folder, Node LICENSE and new installer archive.');
if((await stat(license)).size<1000)throw Error('Missing Node.js license.');
const target=resolve(file);
const temp=await mkdtemp(join(dirname(target),'installer-'));
try{
 const launcher=windows?'Start Willowbrook.cmd':'start.sh';
 const runtime=windows?'node.exe':'node';
 const entries=[archiveName,manifestName,'publisher.pem','start.mjs','setup.html','manager.mjs','releases.mjs',launcher];
 if(windows)entries.push('Recover Owner Password.cmd');
 else entries.push('vps.sh','relay.sh');
 entries.push('worker.mjs');
 entries.push('town.webp','fredoka-latin-wght-normal.woff2','fredoka-OFL.txt','verify.mjs','voice-check.mjs','migrate.mjs');
 for(const name of entries)await copyFile(join(release,name),join(temp,name));
 await copyFile(linuxNode||process.execPath,join(temp,runtime));
 await copyFile(license,join(temp,'NODE-LICENSE.txt'));
 if(!windows){
  await chmod(join(temp,launcher),0o755);
  await chmod(join(temp,runtime),0o755);
 }
 const archive=join(temp,windows?'family.zip':'family.tar.gz');
 execFileSync('tar',[windows?'-acf':'-czf',archive,'-C',temp,...entries,runtime,'NODE-LICENSE.txt']);
 if(file.endsWith('.run')){
  const script=(await readFile(new URL('./linux-installer.sh',import.meta.url),'utf8')).replaceAll('\r\n','\n').trimEnd()+'\n';
  const header=script.replace('@SHA@',await digest(archive)).replace('@LINE@',String(script.split('\n').length));
  async function* contents(){yield header;yield* createReadStream(archive);}
  await pipeline(contents(),createWriteStream(target,{flags:'wx',mode:0o755}));
 }else await copyFile(archive,target,constants.COPYFILE_EXCL);
}finally{await rm(temp,{recursive:true,force:true});}
