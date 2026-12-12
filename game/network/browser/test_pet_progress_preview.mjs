import assert from 'node:assert/strict';
import {readFileSync,mkdtempSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {makeStore} from './standalone-runtime/world-store.mjs';
import {createPreviewPets} from './pet_progress_preview.mjs';

const catalog = readFileSync(new URL('../../pets/catalog.gd',import.meta.url),'utf8');
const species = JSON.parse(catalog.match(/const SPECIES := (\[.*\])/)[1]);
const profile = {
 id:'player', stars:8*species.length, ownedPets:['fish'], pet:'fish',
 previewPets:{activeId:'old-fish',owned:[{id:'old-fish',species:'fish'}]}
};
const service = createPreviewPets({state:{homes:[]},bankStatus:()=>({}),save(){}});
const player = {profile,zone:'vet',x:0,y:0,z:1,updated:100,grounded:true};
const adopt = kind => service.apply(player,{action:'pets',operation:'adopt',species:kind,requestId:'adoption-'+kind},100);
assert.equal(species.length,23);
assert.deepEqual(service.snapshot(profile).pets,{owned:[],activeId:null});
assert.equal(service.companion(profile),null);
assert.ok(adopt('fish').error);
for (const kind of species) assert.ok(adopt(kind).text,kind);
assert.equal(profile.stars,0);
assert.deepEqual(service.homePetSpecies(profile),species);
profile.previewPets.activeId = profile.previewPets.owned[1].id;
assert.equal(service.companion(profile),species[0]);

// Exercise the actual account loader too. The old one-per-kind field and the
// later receipt-backed adoptions can coexist, including two of the same pet.
const dir = mkdtempSync(join(tmpdir(),'willowbrook-pets-'));
try {
 const file = join(dir,'test.json');
 const store = makeStore(file);
 store.setSettings({registrationEnabled:true});
 const {profile:old} = store.auth({type:'register',username:'pet_fixture',password:'temporary-example'});
 const all = [...species,'fish'];
 const purchases = [...all,'dog'].map((species,i)=>({id:'saved-pet-'+i,species}));
 old.pet = 'tiger';
 old.ownedPets = all;
 old.previewPets = {owned:purchases,activeId:purchases.at(-1).id};
 old.stars = 19;
 store.save();
 const expected = [...species.map(kind=>({id:'legacy-'+kind,species:kind})),...purchases.filter(row=>row.species!=='fish')];
 for (const activeId of [purchases.at(-1).id,'legacy-tiger']) {
  const reopened = makeStore(file);
  const saved = reopened.state.profiles.pet_fixture;
  const pets = createPreviewPets(reopened);
  assert.deepEqual(pets.snapshot(saved).pets,{owned:expected,activeId});
  assert.equal(pets.companion(saved),expected.find(row=>row.id===activeId).species);
  assert.equal(saved.stars,19);
  delete saved.previewPets.activeId;
  reopened.save();
 }
} finally {
 rmSync(dir,{recursive:true,force:true});
}
console.log('PASS adoptable catalog, legacy ownership, duplicate adoptions and active IDs across reloads, fish excluded');
