// The numeric IDs for the original six homes are part of existing saves.
const townDoorCoordinates = [
 [-51,-19],[-51,5],[-51,29],[51,-19],[51,5],[51,29]
];
export const townHomeAddresses = Object.freeze(townDoorCoordinates.map(([x,z],lot)=>
 Object.freeze({id:lot,zone:'town',block:null,lot,door:Object.freeze([x,z])})
));

export const townHomeAddress = id => Number.isSafeInteger(id) && id>=0 ? townHomeAddresses[id] ?? null : null;

// Neighborhood addresses are stable even when their scene isn't loaded.
// These identify lots; they do not make the lots claimable until the map is wired up.
export const neighborhoodBlockSize = 8;
export function neighborhoodAddress(block,lot){
 if(!Number.isSafeInteger(block)||block<0||
    !Number.isSafeInteger(lot)||lot<0||lot>=neighborhoodBlockSize)return null;
 return {zone:'neighborhood',block,lot};
}

export function resolveTownHome(store,id){
 const address=townHomeAddress(id);
 if(!address)return null;
 const home=store.state.homes[id];
 return home?.id===id ? {address,home} : null;
}
