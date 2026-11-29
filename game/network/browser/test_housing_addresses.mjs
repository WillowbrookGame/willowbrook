import assert from 'node:assert/strict';
import {townHomeAddresses,townHomeAddress,resolveTownHome,neighborhoodAddress} from './housing_addresses.mjs';

assert.deepEqual(townHomeAddresses.map(a=>a.door),[[-51,-19],[-51,5],[-51,29],[51,-19],[51,5],[51,29]]);
const homes=townHomeAddresses.map(a=>({id:a.id,owner:a.id+10,furniture:[]}));
const store={state:{homes}};
for(const address of townHomeAddresses){
 const result=resolveTownHome(store,address.id);
 assert.equal(result.address,address);
 assert.equal(result.home,homes[address.id]);
 assert.ok(Object.isFrozen(address.door));
}
for(const id of [6,-1,0.5,'0','constructor',NaN,Infinity])assert.equal(resolveTownHome(store,id),null);
const misplaced={state:{homes:[homes[1],homes[0]]}};
assert.equal(resolveTownHome(misplaced,0),null);

const addresses=[0,1].flatMap(block=>Array.from({length:8},(_,lot)=>neighborhoodAddress(block,lot)));
assert.equal(new Set(addresses.map(a=>JSON.stringify(a))).size,16);
for(const [block,lot] of [[0,8],[-1,0],['0',0],[0,0.5],[Infinity,0]])assert.equal(neighborhoodAddress(block,lot),null);
console.log('Housing addresses: original Town doors unchanged; separate eight-lot blocks');
