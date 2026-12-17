# lua-utils

Shared Lua modules for Zoidberg's recipes: build steps and helper functions that many recipes would otherwise repeat. A recipe loads one with `REQUIRE` (Zoi 1.35.7+):

```lua
local autotools = REQUIRE("autotools") -- lua-utils/autotools.lua
```

See [`REQUIRE`](https://zillowe.qzz.io/docs/zds/zoi/lua-api#requirename-zoi-1357) in Zoi's Lua API.

## Modules

| Module      | For                                                                                         |
| :---------- | :------------------------------------------------------------------------------------------ |
| `sh`        | Quoting shell words, and running a checked step with variables (the others build on it)    |
| `once`      | Split packages: a `prepare()` or `build()` step done only once for all sub-packages          |
| `files`     | Split packages: keeping or removing paths of the staged root, failing when nothing matches |
| `autotools` | `./configure`, `make`, `make install`, `make check`                                         |
| `meson`     | `meson setup` with Arch Linux's arch-meson defaults, compile, install, test                 |
| `cmake`     | CMake with Ninja and build type None, as Arch Linux builds, install, test                  |
| `python`    | Wheels built with `python -m build` and installed with `installer`; import tests           |
| `perl`      | `Makefile.PL` modules into the vendor directories; load tests                              |

## Rules

- **Build steps and helpers only.** A recipe's `metadata` (name, version, sources, authors, links, sub-packages) and `dependencies` stay in the recipe, written out, so someone reading the recipe alone can understand the package. Call modules from `prepare`, `build`, `package` and `test`.
- **One file, one purpose.** `lua-utils/<name>.lua`, named with lowercase letters, digits, `-` and `_`, returning a table of functions. Start it with a comment on what it is for.
- **Documented functions.** Each function says what it does, what it takes and what it runs, like the recipe code it replaces did.
- **Explicit over clever.** A helper takes what differs between recipes (directory, options) as arguments and does nothing the recipe cannot see. When a recipe needs something different, it writes those steps itself instead of the module growing an option for it.
- **Rebuilds.** As with a change to a recipe's own build steps, a change to a module reaches the packages that use it with their next version or revision. Bump the revision of the recipes that use it (`rg -l 'REQUIRE\("<name>"\)'`) when their archives must change now.
- **Bundles.** `zoi package bundle` copies the modules a recipe loads into the bundle's own `lua-utils`, so builds from bundles (as CI's) find them. `zoi package doctor` reports a module that cannot be found.
