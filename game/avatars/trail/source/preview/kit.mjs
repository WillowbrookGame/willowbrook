// Shared by the offline preview and the command-line GLB builder.
// Slots are face, hairstyle, outfit, shoes, hat, bag, skin, hair color, freckles.
export const names = ['Finn','Kai','Leo','Mia','Zoe','June'];
export const presets = [
  [0,0,0,0,1,1,0,0,1], [1,0,1,1,0,2,4,1,0], [2,0,2,2,2,0,1,3,1],
  [3,0,3,3,0,0,2,2,0], [4,0,4,1,3,0,5,1,0], [5,0,5,3,0,3,3,4,1]
];
export const hairstyles = [['Shaggy','Side sweep'],['Short curls','Fade'],['Spikes','Messy fringe'],
  ['Ponytail','Long layers'],['Puffs','Braids'],['Bob','Pigtails']];
export const options = [names, null,
  ['Trail jacket','Team seven','Overalls','Daisy dress','Hoodie','Sailor'],
  ['Canvas','Runners','Hiking boots','Bow sneakers'],
  ['None','Sun hat','Ball cap','Beanie'], ['None','Daypack','Explorer','Bear bag'],
  ['Peach','Honey','Sand','Almond','Chestnut','Cocoa'],
  ['Auburn','Espresso','Gold','Walnut','Copper','Plum'], ['Off','On']
];
export const skin = [
  ['ffbd8d','e98058','ff8e75','bc593a'], ['e3a06f','b56449','ed826b','a85832'],
  ['ffdab5','e99972','ffa68e','c47455'], ['c27e55','965139','d96653','833e29'],
  ['945137','75392c','ba554f','5b2c21'], ['6f3b2d','572a27','98473e','391e21']
];
export const hair = [
  ['602b1b','833f25','9f522f','602920'], ['231723','33202a','4d3335','201626'],
  ['88461d','eca64a','ffcb65','ba6427'], ['412222','5b3026','77432e','422324'],
  ['8d321e','c44d24','eb7239','9b361d'], ['4a2443','6b365d','96527c','421e3f']
];

export function parts([person,cut,outfit,shoes,hat,bag]) {
  const style = person*2+cut;
  return ['Face'+person, 'Hair'+style, hat ? 'Hat'+hat : 'Crown'+style,
    'Outfit'+outfit,'Sleeves'+outfit,'Shoes'+shoes,...(bag ? ['Bag'+bag] : [])];
}

export function pixels(swatches, look) {
  const palette = swatches.slice();
  palette.splice(0,4,...skin[look[6]]);
  palette.splice(7,4,...hair[look[7]]);
  if (!look[8]) palette[3] = palette[2];
  const data = new Uint8Array(64*64*4);
  for (let y=0; y<64; y++) for (let x=0; x<64; x++) {
    const rgb = parseInt(palette[((7-(y>>3))*8+(x>>3))%palette.length],16);
    data.set([rgb>>16,rgb>>8,rgb,255],(y*64+x)*4);
  }
  return data;
}

// Only the two Blender exports supplied with this kit are read here. Both use
// one binary buffer, tightly packed accessors and the same named joint order.
export function readGLB(bytes) {
  const length = new DataView(bytes.buffer,bytes.byteOffset).getUint32(12,true);
  const json = JSON.parse(new TextDecoder().decode(bytes.subarray(20,20+length)));
  const bin = bytes.subarray(28+length);
  function view(id) {
    const v = json.bufferViews[id], start = v.byteOffset || 0;
    return bin.subarray(start,start+v.byteLength);
  }
  function array(id) {
    const a=json.accessors[id], data=view(a.bufferView);
    const Type={5121:Uint8Array,5123:Uint16Array,5125:Uint32Array,5126:Float32Array}[a.componentType];
    const size={SCALAR:1,VEC2:2,VEC3:3,VEC4:4,MAT4:16}[a.type];
    if (!Type || !size || json.bufferViews[a.bufferView].byteStride) throw Error('Unexpected accessor');
    return new Type(data.buffer,data.byteOffset+(a.byteOffset||0),a.count*size);
  }
  const meshes = new Map(json.nodes.filter(n=>n.mesh!=null).map(n=>[n.name,json.meshes[n.mesh]]));
  return {json,view,array,meshes};
}

const concat = arrays => {
  const bytes = new Uint8Array(arrays.reduce((n,a)=>n+a.length,0));
  let offset=0;
  for (const a of arrays) { bytes.set(a,offset); offset+=a.length; }
  return bytes;
};
function word(n,little=false) {
  const d = new DataView(new ArrayBuffer(4));
  d.setUint32(0,n,little);
  return new Uint8Array(d.buffer);
}
const utf = str => new TextEncoder().encode(str);
async function png(colors) {
  // Encode the same 64px RGBA texture in Node and in the browser.
  const chunk=(type,data)=>{
    const bytes=concat([utf(type),data]);
    let crc=-1;
    for (const b of bytes) {
      crc^=b;
      for(let j=0;j<8;j++) crc=(crc>>>1)^((crc&1)?0xedb88320:0);
    }
    return concat([word(data.length),bytes,word(~crc)]);
  };
  const rows=new Uint8Array(64*257);
  for(let y=0;y<64;y++)rows.set(colors.subarray(y*256,y*256+256),y*257+1);
  const compressed = new Blob([rows]).stream().pipeThrough(new CompressionStream('deflate'));
  return concat([Uint8Array.of(137,80,78,71,13,10,26,10),
    chunk('IHDR',Uint8Array.of(0,0,0,64,0,0,0,64,8,6,0,0,0)),
    chunk('IDAT',new Uint8Array(await new Response(compressed).arrayBuffer())),
    chunk('IEND',new Uint8Array())]);
}

export async function exportGLB(rig,kit,swatches,look) {
  // Copy the original animation curves verbatim. Only copy the worn meshes
  // into the output file, leaving them independently editable in Blender.
  const doc=structuredClone(rig.json);
  const joints=g=>g.json.skins[0].joints.map(i=>g.json.nodes[i].name).join('/');
  if(joints(rig)!==joints(kit))throw Error('Joint order changed');
  doc.bufferViews=[]; doc.accessors=[]; doc.meshes=[];
  const chunks=[];
  let offset=0;
  function append(bytes,attributes={}) {
    const index=doc.bufferViews.push({...attributes,buffer:0,byteOffset:offset,byteLength:bytes.length})-1;
    const pad=(4-bytes.length%4)%4;
    chunks.push(bytes,new Uint8Array(pad));
    offset+=bytes.length+pad;
    return index;
  }
  function copier(source) {
    const accessors=new Map(),views=new Map();
    return id=>{
      if (!accessors.has(id)) {
        const a=source.json.accessors[id], v=a.bufferView;
        if(!views.has(v)) views.set(v,append(source.view(v),source.json.bufferViews[v]));
        accessors.set(id,doc.accessors.push({...a,bufferView:views.get(v)})-1);
      }
      return accessors.get(id);
    };
  }
  const curve=copier(rig), attribute=copier(kit);
  doc.skins[0].inverseBindMatrices=curve(doc.skins[0].inverseBindMatrices);
  for (const clip of doc.animations) for (const s of clip.samplers) {
    s.input=curve(s.input);
    s.output=curve(s.output);
  }
  const body=doc.nodes.findIndex(n=>n.mesh!=null);
  const root=doc.nodes[doc.scenes[0].nodes[0]];
  for (const name of parts(look)) {
    const mesh=structuredClone(kit.meshes.get(name));
    mesh.name=name;
    for (const primitive of mesh.primitives) {
      for(const key of Object.keys(primitive.attributes))
        primitive.attributes[key]=attribute(primitive.attributes[key]);
      primitive.indices=attribute(primitive.indices);
    }
    const node={name,skin:0,mesh:doc.meshes.push(mesh)-1};
    if (node.mesh===0) doc.nodes[body]=node;
    else root.children.push(doc.nodes.push(node)-1);
  }
  doc.images[0].bufferView=append(await png(pixels(swatches,look)));
  doc.samplers[0].minFilter=9728;
  doc.buffers=[{byteLength:offset}];
  doc.asset.generator='Willowbrook character studio';
  doc.asset.extras={character:names[look[0]],look};
  const json=utf(JSON.stringify(doc)), pad=new Uint8Array((4-json.length%4)%4).fill(32);
  const n=json.length+pad.length;
  return concat([utf('glTF'),word(2,true),word(28+n+offset,true),word(n,true),utf('JSON'),
    json,pad,word(offset,true),utf('BIN\0'),...chunks]);
}
