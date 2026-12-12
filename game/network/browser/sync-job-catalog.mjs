import {createHash} from 'node:crypto';
import {readFile,writeFile} from 'node:fs/promises';

// Synchronize just the generated data file. Other runtime integrity entries
// remain pinned and are checked independently by test-standalone-runtime.mjs.
const source=new URL('../../progression/web_tasks.json',import.meta.url);
const asset='public/job-catalog.json';
const mirror=new URL('./standalone-runtime/'+asset,import.meta.url);
const index=new URL('./standalone-runtime-manifest.json',import.meta.url);
const data=await readFile(source);
JSON.parse(data.toString('utf8'));
const manifest=JSON.parse(await readFile(index,'utf8'));
if(!Object.hasOwn(manifest.files,asset))throw Error('Shared job catalog is missing from the pinned runtime manifest');
manifest.files[asset]={bytes:data.length,sha256:createHash('sha256').update(data).digest('hex')};
await writeFile(mirror,data);
await writeFile(index,JSON.stringify(manifest,null,2)+'\n');
