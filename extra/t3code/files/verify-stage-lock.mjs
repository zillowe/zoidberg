// Zoidberg (@extra/t3code): checks that every package in the staged app's
// lockfile is one upstream's pnpm-lock.yaml pins, with the same resolution
// (integrity hash, or tarball for the few non-registry packages). The stage
// is resolved from the registry in prepare() (upstream installs it without a
// lockfile); this keeps it to the dependency set upstream locked.
//
// Usage: node verify-stage-lock.mjs <upstream pnpm-lock.yaml> <stage pnpm-lock.yaml>
import * as NodeFS from "node:fs";

// Maps each `packages:` entry ("name@version") to its resolution line, in
// every YAML document of the file (pnpm 11 and later write the package
// manager's own lockfile as a first document).
function resolutions(file) {
  const entries = new Map();
  let inPackages = false;
  let key;
  for (const line of NodeFS.readFileSync(file, "utf8").split("\n")) {
    if (/^\S/.test(line)) {
      inPackages = line === "packages:";
      key = undefined;
      continue;
    }
    if (!inPackages) continue;
    const entry = /^ {2}(\S.*):$/.exec(line);
    if (entry) {
      key = entry[1].replace(/^'(.*)'$/, "$1");
      continue;
    }
    const resolution = /^ {4}resolution: (.*)$/.exec(line);
    if (resolution && key !== undefined) {
      entries.set(key, resolution[1]);
      key = undefined;
    }
  }
  return entries;
}

const [upstreamFile, stageFile] = process.argv.slice(2);
const upstream = resolutions(upstreamFile);
const stage = resolutions(stageFile);
if (stage.size === 0) {
  throw new Error(`${stageFile} lists no packages`);
}
const problems = [];
for (const [key, resolution] of stage) {
  const pinned = upstream.get(key);
  if (pinned === undefined) {
    problems.push(`${key}: not in upstream's lockfile`);
  } else if (pinned !== resolution) {
    problems.push(`${key}: ${resolution} differs from upstream's ${pinned}`);
  } else if (!/integrity: sha(512|384|256|1)-/.test(resolution)) {
    problems.push(`${key}: no integrity hash (${resolution})`);
  }
}
if (problems.length > 0) {
  console.error(`The staged app's dependencies are not the ones upstream locked:\n  ${problems.join("\n  ")}`);
  process.exit(1);
}
console.log(`${stage.size} staged packages match upstream's lockfile.`);
