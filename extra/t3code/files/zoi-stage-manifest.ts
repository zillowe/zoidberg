// Zoidberg (@extra/t3code): writes the package.json and pnpm-workspace.yaml
// that scripts/build-desktop-artifact.ts gives its staged app on Linux, with
// the same exported functions and the same inputs, so prepare() can resolve
// and check the stage's dependencies before the offline build. Copied into
// scripts/ and run there as `node scripts/zoi-stage-manifest.ts <dir> <arch>`.
import * as NodeFS from "node:fs";
import * as NodePath from "node:path";

import * as NodeServices from "@effect/platform-node/NodeServices";
import * as Effect from "effect/Effect";

import rootPackageJson from "../package.json" with { type: "json" };
import desktopPackageJson from "../apps/desktop/package.json" with { type: "json" };
import serverPackageJson from "../apps/server/package.json" with { type: "json" };
import {
  createStagePatchedDependencies,
  createStageWorkspaceConfig,
  readWorkspaceConfig,
  resolveDesktopRuntimeDependencies,
  resolveMergedStageDependencies,
} from "./build-desktop-artifact.ts";
import { resolveCatalogDependencies } from "./lib/resolve-catalog.ts";

const [outputDir, arch] = process.argv.slice(2);
if (!outputDir || (arch !== "x64" && arch !== "arm64")) {
  throw new Error("usage: zoi-stage-manifest.ts <output dir> <x64|arm64>");
}

const workspaceConfig = await Effect.runPromise(
  readWorkspaceConfig().pipe(Effect.provide(NodeServices.layer)),
);
const catalog = workspaceConfig.catalog ?? {};
const overrides = resolveCatalogDependencies(
  workspaceConfig.overrides ?? {},
  catalog,
  "apps/desktop",
);
const serverDependencies = resolveCatalogDependencies(
  serverPackageJson.dependencies,
  catalog,
  "apps/server",
);
const desktopDependencies = resolveDesktopRuntimeDependencies(
  desktopPackageJson.dependencies,
  catalog,
);
const dependencies = resolveMergedStageDependencies({
  platform: "linux",
  serverDependencies,
  desktopDependencies,
  arch,
  fffNodeVersion: serverPackageJson.dependencies["@ff-labs/fff-node"],
});
const workspace = createStageWorkspaceConfig({
  platform: "linux",
  arch,
  allowBuilds: workspaceConfig.allowBuilds ?? {},
  patchedDependencies: createStagePatchedDependencies(
    workspaceConfig.patchedDependencies ?? {},
    dependencies,
  ),
  overrides,
});

NodeFS.mkdirSync(outputDir, { recursive: true });
NodeFS.writeFileSync(
  NodePath.join(outputDir, "package.json"),
  `${JSON.stringify(
    {
      name: "t3code",
      private: true,
      packageManager: rootPackageJson.packageManager,
      dependencies,
      devDependencies: { electron: desktopPackageJson.dependencies.electron },
    },
    null,
    2,
  )}\n`,
);
// JSON is YAML: pnpm reads it as the stage's pnpm-workspace.yaml.
NodeFS.writeFileSync(
  NodePath.join(outputDir, "pnpm-workspace.yaml"),
  `${JSON.stringify(workspace, null, 2)}\n`,
);
