// Local only. Never accepts an existing store or the live host's port.
import {mkdtempSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join,resolve} from 'node:path';
import {startLocalServer} from '../../game/network/browser/server.mjs';
import {islandTravel} from './connected_host.mjs';
import {worldClock} from './connected_clock.mjs';

const [stage,web]=process.argv.slice(2);
if(!stage||!web)throw Error('Pass the connected project folder and its separate Web export folder.');
const accountsDir=mkdtempSync(join(tmpdir(),'island-preview-'));
const seedAccounts=['island_one','island_two'].map(username=>({username,password:crypto.randomUUID()}));
const server=await startLocalServer({port:0,accountsDir,webRoot:resolve(web),seedAccounts,
  worldClock:worldClock(process.argv.find(arg=>arg.startsWith('--clock='))?.slice(8)),
  islandTravel:islandTravel(resolve(stage),{oceanEntry:true,movingJumps:true,openOcean:true}),enableHomeVisits:true,enableNeighborhoods:true});
console.log('http://127.0.0.1:'+server.address.port+'/');
console.log('Local test accounts only. Both can charter or ask for a guided ride.');
for(const account of seedAccounts)console.log(account.username,account.password);
process.once('SIGINT',async()=>{await server.close();});
