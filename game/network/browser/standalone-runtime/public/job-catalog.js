import data from './job-catalog.json' with {type:'json'};

// The Godot client loads the same data file. Freeze server consumers' view so
// runtime state can never accidentally change a job definition.
function freeze(value){
 if(value&&typeof value==='object'){
  for(const child of Object.values(value))freeze(child);
  Object.freeze(value);
 }
 return value;
}
export const jobCatalog=freeze(data);
