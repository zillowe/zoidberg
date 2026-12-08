local version = ZOI.VERSION or "1.16.0"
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- prepare() runs again for every sub-package; fetch and unpack once.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-prepared") then
		return
	end
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/PyO3/maturin/archive/v$VER.tar.gz" -o "maturin-$VER.tar.gz"
		echo "$SHA512  maturin-$VER.tar.gz" | sha512sum -c -
		tar -xf "maturin-$VER.tar.gz"
		export CARGO_HOME="$PWD/cargo-home"
		cd "maturin-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
		touch "$BUILD_DIR/.zoi-prepared"
	]],
		opts
	)
end

function build()
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-built") then
		return
	end
	-- As Arch Linux: the wheel (setuptools-rust builds the maturin binary
	-- into it), from the fetched crates.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "maturin-$VER"
		MATURIN_SETUP_ARGS="--frozen" python -m build --wheel --no-isolation
		touch "$BUILD_DIR/.zoi-built"
	]],
		opts
	)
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
	if args.sub == "python" then
		cmd([[ls "$ROOT"/usr/lib/python3*/site-packages/maturin/__init__.py]], { check = true })
		return true
	end
	cmd([["$ROOT/usr/bin/maturin" --version | grep -F "$VER"]], opts)
	return true
end
