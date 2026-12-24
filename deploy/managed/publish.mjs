// SPDX-License-Identifier: MIT
// Maintainer tool. Keep the signing key outside the checkout and release folder.
import {sign,createPublicKey,createPrivateKey} from 'node:crypto';
import {copyFile,readFile,writeFile,stat,mkdir,mkdtemp,rm,chmod} from 'node:fs/promises';
import {join,resolve} from 'node:path';
import {fileURLToPath} from 'node:url';
import {execFile} from 'node:child_process';
import {promisify} from 'node:util';
import {archiveName,manifestName,digest,validate,stage} from './releases.mjs';
import {tmpdir} from 'node:os';
import {qualify} from './worker.mjs';

export async function publish({archive,version,notes,out,key}){
 const privateKey=createPrivateKey(key);
 if(privateKey.asymmetricKeyType!=='ed25519')throw Error('Use the release Ed25519 key');
 const revision=(await promisify(execFile)('tar',['-xOf',archive,'willowbrook/BUILD-REVISION'],{encoding:'utf8'})).stdout.trim();
 const meta=validate({format:1,version,notes,revision,sha256:await digest(archive),bytes:(await stat(archive)).size});
 await mkdir(out);
 await copyFile(archive,join(out,archiveName));
 const temp=await mkdtemp(join(tmpdir(),'willowbrook-publish-'));
 try{
  await stage(temp,meta,out);
  const root=join(temp,'releases',meta.sha256);
  const server=await readFile(join(root,'game/network/browser/server.mjs'),'utf8');
  if(await stat(join(root,'paintball-runtime')).catch(e=>{if(e.code!=='ENOENT')throw e;})){
   await qualify(root,revision);
   meta.paintball=revision;
  }
  if(!server.includes('updates?.maintenance')||!server.includes('updates?.routeCheck'))throw Error('Release lacks managed verification support');
 }finally{await rm(temp,{recursive:true,force:true});}
 for(const name of ['manager.mjs','releases.mjs','verify.mjs','voice-check.mjs','worker.mjs','migrate.mjs','start.mjs','setup.html','Start Willowbrook.cmd','Recover Owner Password.cmd','start.sh','vps.sh','relay.sh']){
  await copyFile(new URL('./'+name,import.meta.url),join(out,name));
 }
 await chmod(join(out,'start.sh'),0o755);
 for(const name of ['town.webp','fredoka-latin-wght-normal.woff2','fredoka-OFL.txt']){
  await copyFile(new URL('../../browser-preview/welcome/'+name,import.meta.url),join(out,name));
 }
 await writeFile(join(out,'publisher.pem'),createPublicKey(privateKey).export({type:'spki',format:'pem'}));
 const payload=JSON.stringify(meta);
 await writeFile(join(out,manifestName),JSON.stringify({payload,signature:sign(null,Buffer.from(payload),privateKey).toString('base64')}));
}
if(process.argv[1]&&resolve(process.argv[1])===fileURLToPath(import.meta.url)){
 const [archive,version,out,notes]=process.argv.slice(2);
 await publish({archive,version,out,notes,key:await readFile(process.env.WILLOWBROOK_SIGNING_KEY)});
}
