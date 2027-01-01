// The Web export and the authoritative survey come from the same offline bake.
// Server images only need the survey and the manifest, not the rendered scene.
import {createHash} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';

export const mainlandDir = join(import.meta.dirname, 'release');
export const clientFiles = ['mainland.scn', 'groves.bin'];
const digest = bytes => createHash('sha256').update(bytes).digest('hex');

export function mainlandId({validateClient = false} = {}) {
  const manifest = readFileSync(join(mainlandDir, 'manifest.json'));
  const hashes = JSON.parse(manifest);
  const files = ['index.json', 'ground.bin'];
  if (validateClient) files.push(...clientFiles);
  for (const name of files) {
    if (digest(readFileSync(join(mainlandDir, name))) !== hashes[name])
      throw Error('Mainland bake mismatch for ' + name);
  }
  return digest(manifest);
}
