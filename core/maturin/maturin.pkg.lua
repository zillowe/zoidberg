local version = ZOI.VERSION or "1.16.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no signature; this is GitHub's archive of the tag
-- (Arch Linux builds the git tag). The hash matches Gentoo's Manifest.
local sha512 = "38a55be72b3c9a05a02030af34288c09519ee1f36500c4bcb09348827bb24f0ada984352fac37303ac4729281864c9f29011608d9f2caae56c712c2624f0f825"

metadata({
	name = "maturin",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Build and publish crates with pyo3, rust-cpython and cffi bindings",
	website = "https://github.com/PyO3/maturin",
	git = "https://github.com/PyO3/maturin",
	license = "Apache-2.0 OR MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The maturin developers",
		website = "https://github.com/PyO3/maturin",
	},
	bins = { "maturin" },
	sub_bins = { python = {} },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "maturin" },
			hints = { dnf = "maturin", pacman = "maturin" },
		},
	},
	-- As Arch Linux: maturin (the command) and python-maturin (its Python
	-- build backend).
	sub_packages = { "main", "python" },
	main_subs = { "main" },
	tags = { "rust", "build-tool", "python" },
	sources = {
		{
			url = "https://github.com/PyO3/maturin/archive/v" .. version .. ".tar.gz",
			name = "maturin-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/setuptools-rust",
					"zoi:@core/python/wheel",
					"zoi:@core/rust",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/rust",
					"zoi:@core/xz",
				},
			},
			python = {
				required = {
					"zoi:@core/maturin",
					"zoi:@core/python",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

local src = "maturin-" .. version

function prepare()
	-- The crates, fetched once for every sub-package's run.
	once.run("prepared", function()
		sh.run(
			[[
			export CARGO_HOME="$PWD/cargo-home"
			cd "$SRC"
			cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- As Arch Linux: the wheel (setuptools-rust builds the maturin binary
	-- into it), from the fetched crates.
	once.run("built", function()
		sh.run(
			[[
			export CARGO_HOME="$PWD/cargo-home"
			cd "$SRC"
			MATURIN_SETUP_ARGS="--frozen" python -m build --wheel --no-isolation
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	cmd(
		[[
		cd "maturin-$VER"
		python -m installer --destdir="$ROOT" dist/*.whl
		if [ "$SUB" = python ]; then
			rm -r "$ROOT/usr/bin"
		else
			rm -r "$ROOT/usr/lib"
			install -D -m644 -t "$ROOT/usr/share/doc/maturin" Changelog.md README.md
		fi
	]],
		{ check = true, env = { VER = version, SUB = sub } }
	)
	zlicense("maturin-" .. version .. "/license-mit")
	zlicense("maturin-" .. version .. "/license-apache")
end

function test(args)
	if args and args.sub == "python" then
		-- The PEP 517 backend imports from the staged package.
		sh.run([[
			sp="$(ls -d "$ROOT"/usr/lib/python3*/site-packages)"
			PYTHONPATH="$sp" python3 -c '
import maturin
for hook in ("build_wheel", "build_sdist", "get_requires_for_build_wheel", "prepare_metadata_for_build_wheel"):
    assert callable(getattr(maturin, hook)), hook
'
		]])
		return true
	end
	-- maturin's unit tests, from the fetched crates (Arch Linux runs the
	-- whole cargo suite, skipping the integration tests that need the
	-- network or a WASI target; those build many test crates). Then the
	-- staged maturin creates a binary project and builds it into a wheel
	-- offline (it has no dependencies), which must carry the program.
	sh.run(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		(cd "$SRC" && cargo test --frozen --lib)
		M="$ROOT/usr/bin/maturin"
		"$M" --version | grep -qF "maturin $VER"
		w="$(mktemp -d "$PWD/maturin-test.XXXXXX")"
		"$M" new -b bin "$w/zoi-hello"
		(cd "$w/zoi-hello" && "$M" build --offline --compatibility linux -o "$w/dist")
		python3 -c '
import sys, zipfile, glob
whl, = glob.glob(sys.argv[1] + "/zoi_hello-0.1.0-*.whl")
names = zipfile.ZipFile(whl).namelist()
assert "zoi_hello-0.1.0.data/scripts/zoi-hello" in names, names
' "$w/dist"
		rm -rf "$w"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
