# Contributing

Thank you for your interest in contributing to the Zoidberg package registry! This guide covers how to add new packages, report vulnerabilities, and understand our licensing.

## Adding a Package

All package submissions must follow the official [Zoidberg Packaging Guidelines](https://zillowe.qzz.io/docs/zds/zoi/zoidberg-guidelines).

### 1. Directory Structure

Each package lives in its own directory under the appropriate repo tier:

```
zoidberg/
├── core/
│   └── <package-name>/
│       ├── <package-name>.pkg.lua
│       ├── nvchecker.toml      (optional, for auto-updates)
│       ├── *.sec.yaml          (security advisories, if any)
│       ├── patches/            (patch files)
│       ├── keys/pgp/           (upstream signing keys, <FINGERPRINT>.asc)
│       ├── hooks/              (package hooks, *.hook.yaml)
│       └── files/              (units, PAM/config files, scripts, ...)
├── main/
│   └── ...
├── extra/
├── community/
├── zillowe/
├── lua-utils/              (shared build helpers, loaded with REQUIRE)
└── ...
```

Only the recipe, `nvchecker.toml`, `env.toml` and advisories sit at the top of a package directory; see the [package directory layout](https://zillowe.qzz.io/docs/zds/zoi/zoidberg-guidelines#63-package-directory-layout) in the Zoidberg guidelines.

Build steps that many recipes repeat can live in [`lua-utils/`](lua-utils/README.md), loaded with `REQUIRE("<name>")`; metadata and dependencies always stay in the recipe.

Choose the repo based on the package's maturity:

- `core/`: Essential packages and libraries; very common and well-maintained.
- `main/`: Important packages that don't fit in `core` but are essential for most users.
- `extra/`: New or niche packages; less common and may be less actively maintained.
- `community/`: User-submitted packages. New entries start here and may graduate to higher tiers.
- `zillowe/`: Official packages from Zillowe Foundation.

### 2. Package Definition (`.pkg.lua`)

Create a `.pkg.lua` file that describes your package. Use [`@zillowe/hello`](https://github.com/zillowe/hello) as a reference example.

Key requirements:

- `metadata{...}` with the package name, repo tier, version, description, maintainer, and license.
- Lifecycle functions (`prepare`, `build`, `package`, `verify`) to fetch, compile, stage, and verify.
- Dependencies declared via `dependencies{...}` where applicable.
- Comments that describe how things work now, with the current Zoi. Do not mention versions of Zoi ("since Zoi X.Y", "Zoi before X.Y ..."): that is in its release notes. The same goes for scripts and documentation.

Learn more in the [Creating Packages](https://zillowe.qzz.io/docs/zds/zoi/creating-packages) guide.

### 3. Auto-Updates with `nvchecker.toml` (Recommended)

To enable automatic version checks, place an `nvchecker.toml` file next to your `.pkg.lua`. This lets `nvchecker` detect new upstream releases and report them.

Its section is named after the package. In a nested repository it also carries the repository's last part: `[perl-clone]` for `@core/perl/clone`, `[alsa-lib]` for `@core/alsa/lib`.

**GitHub source:**

```toml
[<package-name>]
source = "github"
github = "owner/repo"
use_max_tag = true
```

**GitLab source:**

```toml
[<package-name>]
source = "gitlab"
gitlab = "namespace/project/path"
use_max_tag = true
```

See existing examples:

- [`@zillowe/zbsdiff`](./zillowe/zbsdiff/nvchecker.toml) (GitLab)
- [`@zillowe/hello`](./zillowe/hello/nvchecker.toml) (GitHub)

New versions are listed in the "Packages Dashboard" issue. While updates are switched on (the CI/CD variable `UPDATES`), a maintainer can tick a version there to get a merge request with it. Without a tick nothing is opened. If the merge request can't be made, the reason appears next to the entry. A maintainer reviews and merges every update. Groups that are updated together, and packages updated by hand only, are in [`scripts/updates/updates.toml`](./scripts/updates/updates.toml).

### 4. Submitting

Create a Merge Request on [GitLab](https://gitlab.com/zillowe/zillwen/zusty/zoidberg/-/merge_requests). Issues for package requests can also be opened on any of the [Zoidberg mirrors](./README.md#mirrors).

Make sure your MR:

- Follows the [Zoidberg Packaging Guidelines](/docs/zds/zoi/zoidberg-guidelines).
- Includes a complete `.pkg.lua` with all required lifecycle functions.
- Optionally includes an `nvchecker.toml` for auto-update support.
- Has been tested locally with `zoi package build --type <type> <package>.pkg.lua`.

### 5. Library Updates That Break the ABI

CI compares every build with the previous one (`zoi package abi-diff`). When a library drops a shared object (`libfoo.so.1` becomes `libfoo.so.2`) or symbol versions, programs built against the old build stop starting, so CI **does not publish it** and lists the recipes that depend on it. A library that no other recipe depends on (a package's own private libraries, like BIND's versioned `libisc-9.20.x.so`) is only noted, since nothing else needs rebuilding. Build jobs run side by side, so those can only be rebuilt against the new library once it is published:

1. Publish the library on purpose: put `[abi-break]` in the message of the commit that changes its recipe, or run a pipeline on `main` with `ALLOW_ABI_BREAK=1` and `CHANGED_SINCE` set to the commit before your push.
2. In the next push, bump the `revision` of every listed dependent, so it is rebuilt against the new library.

### 6. Applications in Software Centers

The Software Center, Discover and GNOME Software show an application from the MetaInfo file (`/usr/share/metainfo`) and desktop entry it installs. Install upstream's when it has them. For what is missing, set `title`, `long_description`, `icon`, `screenshots` and `categories` in `metadata()` (see [Creating Packages](/docs/zds/zoi/creating-packages)); no revision bump is needed for these.

- An application with a desktop entry but no MetaInfo needs none of its own: `scripts/appstream-catalog.py` makes it from the entry and the recipe.
- Take screenshots from upstream's own site or repository, at a tag or commit when possible, and look at them first. Without a good one, set none.
- `screenshots` are for one application: the one named like the package, or its only one. Those of a package's other applications go in `SCREENSHOTS` in the script.
- A desktop entry that is not an application (a helper or demo) goes into `HELPERS` in that script; what to show of a package with several goes into `APPLICATIONS`.

The CI job `appstream-catalog` ends with a list of the applications that still lack something.

### 7. Moving or Renaming a Package

A package that moves to another repository, is renamed or is merged into another one needs an entry for its old ID in the new recipe, up to the last version published under it: `replaces = { "@core/old-name<=1.2.3" }`, or `sub_replaces` if it becomes a sub-package. Without it, installed copies stay on their last build. A package without a successor goes into `obsolete.yaml`.

- `python3 -I scripts/check-moved.py` names what is missing, compared with `origin/main`. CI runs it too, as a warning.
- For Zoi a move is a first install of the new package, followed by the removal of the old one: `post_install` runs again, and then the old recipe's `pre_remove` and `post_remove`. Make sure the new hooks keep what the user has chosen, and that the old ones don't undo what the new ones did (see `core/docbook/xml` and `main/parlex/desktop`).

## Reporting Security Vulnerabilities

If you discover a security vulnerability in a Zoidberg package, please report it by following the [Security Advisories guide](/docs/zds/zoi/guides/security-advisories).

In short:

1. Create a `.sec.yaml` advisory file in the package's directory.
2. Use a temporary ID format: `ZSA-YYYY-TEMP.sec.yaml`.
3. Submit a Merge Request on [GitLab](https://gitlab.com/zillowe/zillwen/zusty/zoidberg). The advisory gets its ID once it is merged.

### The Advisories Dashboard

Every morning a scheduled job (`advisories`) checks the current version of every package against OSV.dev, Alpine Linux's and Debian's trackers and kernel.org's CVE records. It adds the severity from CVE.org or Red Hat, how likely an attack is ([EPSS](https://www.first.org/epss/)) and whether attacks are known (CISA). What the registry has no advisory for is kept in the "Security Advisories Dashboard" issue, and the website's [advisory search](https://zillowe.qzz.io/zds/zoidberg/advisories) shows it as not in the registry yet.

The issue starts with a table of the packages, the most urgent first, and what to do about each. Tick a box, and the next run does it:

- **Update**: opens a merge request with the version that has the fixes and its hashes, or an issue when the recipe needs more than that.
- **Patch**: opens an issue with where other distributions keep their patches.
- **Add the advisories**, one or all: opens a merge request with the `.sec.yaml` files. Closing it ignores them.
- **Not affected**, **won't fix** or **later**: hides them, and lists them under "Decided", where a box takes the decision back. "Won't fix" ends when attacks are known, and "later" after 30 days, or sooner with a fix or an attack.

To make it say the right thing:

- A CVE that a recipe or the header of one of its patches names is taken as fixed, so name the CVE in patches you add.
- `scripts/advisories/names.toml` holds the names other distributions use for a package, and advisories that never concern Zoidberg, with the reason.
- Try it without changing anything: `python3 -I scripts/advisories/advisories.py --output advisories.md --only @core/curl`.

## License

All package definitions (`.pkg.lua`, `nvchecker.toml`, and related metadata files) in this registry are licensed under Apache 2.0 unless explicitly stated otherwise in a `LICENSE` file in the package directory.

The upstream software distributed by these packages is governed by its own respective licenses.
