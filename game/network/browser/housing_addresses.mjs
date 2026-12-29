import {neighborhoodDoor} from './standalone-runtime/public/neighborhood-housing.js';

// The numeric IDs for the original six homes are part of existing saves.
const townDoorCoordinates = [
 [-51,-19],[-51,5],[-51,29],[51,-19],[51,5],[51,29]
];
export const townHomeAddresses = Object.freeze(townDoorCoordinates.map(([x,z],lot)=>
 Object.freeze({id:lot,zone:'town',block:null,lot,door:Object.freeze([x,z])})
));

export const townHomeAddress = id => Number.isSafeInteger(id) && id>=0 ? townHomeAddresses[id] ?? null : null;

// Neighborhood addresses are stable even when their scene isn't loaded.
// The scene contract is checked by test_neighborhood_block.gd.
export const neighborhoodBlockSize = 8;

// Cedar Grove exists as a visitable map before its first home is assigned.
// Derive later destinations from the append-only store, not from session state.
export const openNeighborhoodCount = homes => homes ? Math.max(1,(homes.length-townHomeAddresses.length)/neighborhoodBlockSize) : 0;
export const isOpenNeighborhood = (homes,block) => Number.isSafeInteger(block) && block>=0 && block<openNeighborhoodCount(homes);
export function neighborhoodAddress(block,lot){
 if(!Number.isSafeInteger(block)||block<0||
    !Number.isSafeInteger(lot)||lot<0||lot>=neighborhoodBlockSize)return null;
 return {zone:'neighborhood',block,lot};
}

export function resolveHome(store,id){
 if(!Number.isSafeInteger(id)||id<0)return null;
 const home=store.state.homes[id];
 if(home?.id!==id)return null;
 const town=townHomeAddress(id);
 if(town)return {address:town,home};
 const addr=home.address;
 const lot=addr?.lot,block=addr?.block;
 if(addr?.zone!=='neighborhood'||!neighborhoodAddress(block,lot)||id!==townHomeAddresses.length+block*neighborhoodBlockSize+lot)return null;
 const coordinates=neighborhoodDoor(id);
 if(!coordinates)return null;
 const {x,z,side,mailbox}=coordinates;
 return {home,address:{...addr,id,door:[x,z],mailbox,safeExit:[x,-10.7*side]}};
}

export function resolveTownHome(store,id){
 return townHomeAddress(id) ? resolveHome(store,id) : null;
}

export const atHomeZone=(pose,address)=>pose?.zone===address.zone&&
 (address.zone!=='neighborhood'||(pose.housingBlock===address.block&&pose.residential!==false));
