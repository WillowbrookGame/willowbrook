// Shared by the export and the account server. No player data or replay paths.
import {createHash} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';

export const chartFiles = [
  'geography.json', 'coast.json', 'survey.json', 'connected_routes.json',
  'voyage_ports.json', 'voyage_basin.json', 'ocean_grid.json'
];

export function chartId(dir = import.meta.dirname) {
  const hash = createHash('sha256');
  for (const file of chartFiles) {
    const data = readFileSync(join(dir, file));
    JSON.parse(data);
    hash.update(file).update('\0').update(data).update('\0');
  }
  return hash.digest('hex');
}
