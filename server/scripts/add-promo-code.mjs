#!/usr/bin/env node
// Add a lifetime-Pro promo code straight to the production database, without writing the code (or its hash) anywhere
// in the repository. Run it from server/ on your own computer, where wrangler is signed in:
//
//   node scripts/add-promo-code.mjs            (asks for the code; nothing is shown while you type)
//
// The code is trimmed and upper-cased, hashed as sha256('mc-promo|' + CODE) (the same as src/promo.js), and inserted
// with max_uses 1. Running it again with the same code changes nothing (INSERT OR IGNORE).
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';

function ask(q) {
  return new Promise((resolve) => {
    const { stdin, stdout } = process;
    stdout.write(q);
    let s = '';
    stdin.setRawMode && stdin.setRawMode(true);
    stdin.resume(); stdin.setEncoding('utf8');
    stdin.on('data', function on(ch) {
      if (ch === '\r' || ch === '\n' || ch === '\u0004') { stdin.setRawMode && stdin.setRawMode(false); stdin.pause(); stdin.removeListener('data', on); stdout.write('\n'); resolve(s); }
      else if (ch === '\u0003') process.exit(1);
      else if (ch === '\u007f') s = s.slice(0, -1);
      else s += ch;
    });
  });
}

const code = (await ask('Promo code: ')).normalize('NFKC').replace(/\s+/g, '').toUpperCase();
if (!/^[A-Z0-9_-]{4,32}$/.test(code)) { console.error('Use 4–32 letters, digits, - or _.'); process.exit(1); }
const hash = createHash('sha256').update('mc-promo|' + code).digest('hex');
const sql = `INSERT OR IGNORE INTO promo_codes (code_hash, grant_kind, max_uses, uses, active, label, created_at) VALUES ('${hash}', 'pro_lifetime', 1, 0, 1, 'lifetime pro', ${Date.now()})`;
execFileSync('npx', ['wrangler', 'd1', 'execute', 'moment-cut', '--remote', '--command', sql], { stdio: 'inherit' });
console.log('Done. The code works once, for one account.');
