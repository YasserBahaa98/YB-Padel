// exact-replace helper: node tools/ed.mjs < patch      blocks of:  @@ file / <<< / old / === / new / >>>
import fs from 'fs';
const src = fs.readFileSync(0, 'utf8').replace(/\r/g, '');
let file = '';
for (const m of src.matchAll(/^@@ (.+)$|^<<<\n([\s\S]*?)\n===\n([\s\S]*?)\n?>>>$/gm)) {
  if (m[1]) { file = m[1].trim(); continue; }
  const s = fs.readFileSync(file, 'utf8').replace(/\r/g, '');
  const n = s.split(m[2]).length - 1;
  if (n !== 1) { console.log(n ? `AMBIGUOUS x${n}` : 'MISSING', file, m[2].slice(0, 90)); process.exitCode = 1; if (!n) continue; }
  fs.writeFileSync(file, s.replace(m[2], () => m[3]));
}
