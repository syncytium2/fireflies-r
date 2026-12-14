// Run fit.R inside webR (R compiled to WebAssembly) under Node and report.
import { WebR } from 'webr';
import fs from 'node:fs';

const here = new URL('.', import.meta.url).pathname;
const t0 = Date.now();
const webR = new WebR();
await webR.init();
console.log(`webR up in ${((Date.now() - t0) / 1000).toFixed(1)} s`);

const t1 = Date.now();
await webR.installPackages(['afex', 'emmeans', 'pbkrtest', 'lme4'], { quiet: false });
console.log(`packages installed in ${((Date.now() - t1) / 1000).toFixed(1)} s`);

await webR.FS.writeFile('/home/web_user/demo.csv', fs.readFileSync(here + 'demo.csv'));
await webR.FS.writeFile('/home/web_user/fit.R', fs.readFileSync(here + 'fit.R'));

const sh = await new webR.Shelter();
const r = await sh.captureR(`
  print(R.version.string)
  for (p in c("lme4","pbkrtest","afex","emmeans")) cat(p, as.character(packageVersion(p)), "\\n")
  source("/home/web_user/fit.R")
  t <- system.time(fit_all("/home/web_user/demo.csv", "/home/web_user/webr.csv"))
  cat("total fit seconds:", t[["elapsed"]], "\\n")
`, { captureStreams: true });
for (const o of r.output) console.log(`[${o.type}]`, typeof o.data === "string" ? o.data : "(condition object)");
await sh.purge();

fs.writeFileSync(here + 'webr.csv', await webR.FS.readFile('/home/web_user/webr.csv'));
console.log('wrote webr.csv');
webR.close();
