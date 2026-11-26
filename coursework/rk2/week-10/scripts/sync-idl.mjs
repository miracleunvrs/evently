import { copyFileSync, existsSync, mkdirSync } from 'node:fs';
const dest = existsSync('app') ? 'app/src/idl' : 'idl';
mkdirSync(dest, { recursive: true });
for (const [from, to] of [['idl', 'json'], ['types', 'ts']]) {
  copyFileSync(`target/${from}/evently_treasury.${to}`, `${dest}/evently_treasury.${to}`);
}
console.log('Copied build-generated IDL and types.');
