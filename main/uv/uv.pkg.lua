local version = ZOI.VERSION or "0.14.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no signature for the source (Arch Linux clones the
-- 0.14.0 tag); this is GitHub's archive of the tag, pinned by hash. The hash
-- matches Alpine Linux's APKBUILD (sha512).
local sha512 = "17f3e14b67cf28d5b2a721b890fe7cc273ece160563406c1c2aa3976ea24d3fefb67709ac27552a7f42b14a59d0db568041b41a14e5a8379c839e0f068f626c4"

-- Built as Arch Linux builds it, with maturin: the uv and uvx commands on
-- the system jemalloc, zstd, bzip2 and xz (no self-updater: not
-- --all-features), with completions for bash, elvish, fish and zsh; the
-- Python wrapper module (python-uv) and the uv_build build backend
-- (python-uv-build) from the same build. The crates are fetched (pinned by
-- Cargo.lock) in prepare(), so the build is offline.
-- Split as Arch Linux: main (uv, uvx, completions), python (the `uv`
-- Python module, finding the main package's uv) and build (the uv_build
-- PEP 517 backend, with its own uv-build binary).

metadata({
	name = "uv",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Extremely fast Python package installer and resolver, written in Rust",
	website = "https://docs.astral.sh/uv/",
	git = "https://github.com/astral-sh/uv",
	license = "Apache-2.0 OR MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Astral Software Inc. and the uv contributors",
		website = "https://github.com/astral-sh/uv",
	},
	bins = { "uv", "uvx" },
	sub_packages = { "main", "python", "build" },
	main_subs = { "main" },
	sub_bins = {
		main = { "uv", "uvx" },
		python = {},
		build = { "uv-build" },
	},
	scope = "system",
	-- System scope only, as the other split packages: the Python
	-- sub-packages install into the system site-packages.
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- Two LTO builds (uv and uv-build) with one code unit per crate: too
		-- slow, and too much memory for the link, on the default 2 vCPUs and
		-- 8 GB.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
	},
	types = { "source" },
	sub_compat = {
		main = {
			commands = { "uv", "uvx" },
			hints = { dnf = "uv", pacman = "uv" },
		},
		python = {
			hints = { dnf = "python3-uv", pacman = "python-uv" },
		},
		build = {
			hints = { dnf = "python3-uv-build", pacman = "python-uv-build" },
		},
	},
	tags = { "rust", "python", "package-manager", "cli" },
	sources = {
		{
			url = "https://github.com/astral-sh/uv/archive/refs/tags/" .. version .. ".tar.gz",
			name = "uv-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/jemalloc",
					"zoi:@core/maturin",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/installer",
					"zoi:@core/rust",
					"zoi:@core/xz",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/jemalloc",
					"zoi:@core/zstd",
				},
			},
			python = {
				required = {
					"zoi:@core/python",
					"zoi:@main/uv",
				},
			},
			build = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@core/xz",
				},
			},
		},
	},
})

local src = "uv-" .. version

-- The variables every step needs: the crates fetched into the build
-- directory, and Arch Linux's release profile (thin LTO, one codegen unit,
-- debug information kept for the debug sub-package, Zoi strips).
local build_env = [[
	export CARGO_HOME="$PWD/cargo-home"
	export CARGO_PROFILE_RELEASE_DEBUG=2
	export CARGO_PROFILE_RELEASE_STRIP=false
	export CARGO_PROFILE_RELEASE_LTO=thin
	export CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1
	export CARGO_PROFILE_RELEASE_OPT_LEVEL=3
	export CFLAGS="${CFLAGS:-} -ffat-lto-objects"
	TRIPLE="$(rustc -vV | sed -n 's/host: //p')"
]]

function prepare()
	-- Every crate of Cargo.lock (for all targets: maturin resolves them
	-- itself), fetched once for every sub-package's run.
	once.run("prepared", function()
		sh.run(build_env .. [[
			cd "$SRC"
			cargo fetch --locked
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run(build_env .. [[
			export CARGO_NET_OFFLINE=true
			# As Arch Linux: the system zstd and jemalloc (unprefixed, as
			# its malloc).
			export ZSTD_SYS_USE_PKG_CONFIG=1
			export JEMALLOC_OVERRIDE=/usr/lib/libjemalloc.so
			export CARGO_FEATURE_UNPREFIXED_MALLOC_ON_SUPPORTED_PLATFORMS=1
			cd "$SRC"
			maturin build --locked --release --target "$TRIPLE" --compatibility linux
			maturin build --locked --release --target "$TRIPLE" --compatibility linux \
				-m crates/uv-build/Cargo.toml
			mkdir -p completions
			for shell in bash elvish fish zsh; do
				"target/$TRIPLE/release/uv" --generate-shell-completion "$shell" > "completions/$shell"
			done
		]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	local scripts = {
		main = [[
			B="target/$TRIPLE/release"
			install -Dm755 "$B/uv" "$ROOT/usr/bin/uv"
			install -Dm755 "$B/uvx" "$ROOT/usr/bin/uvx"
			install -Dm644 completions/bash "$ROOT/usr/share/bash-completion/completions/uv"
			install -Dm644 completions/elvish "$ROOT/usr/share/elvish/lib/uv.elv"
			install -Dm644 completions/fish "$ROOT/usr/share/fish/vendor_completions.d/uv.fish"
			install -Dm644 completions/zsh "$ROOT/usr/share/zsh/site-functions/_uv"
			install -Dm644 -t "$ROOT/usr/share/doc/uv" README.md
		]],
		-- The wheel carries the uv binaries too; they come from main.
		python = [[
			python -m installer --destdir="$ROOT" target/wheels/uv-"$VER"-*.whl
			rm -r "$ROOT/usr/bin"
		]],
		build = [[
			python -m installer --destdir="$ROOT" target/wheels/uv_build-"$VER"-*.whl
		]],
	}
	sh.run(build_env .. [[
		cd "$SRC"
	]] .. scripts[sub], { SRC = src, VER = version })

	zlicense(src .. "/LICENSE-APACHE")
	zlicense(src .. "/LICENSE-MIT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- As Arch Linux's check() (upstream's tests need a matrix of
		-- downloaded Pythons): the version; then a project locked and a
		-- requirement compiled from it, offline, and the completions.
		main = [[
			export HOME="$(mktemp -d "$PWD/uv-home.XXXXXX")"
			export UV_OFFLINE=1 UV_NO_CACHE=1
			U="$ROOT/usr/bin/uv"
			"$U" -V | grep -F "uv $VER"
			"$ROOT/usr/bin/uvx" --version | grep -F "$VER"
			P="$HOME/proj"
			mkdir -p "$P"
			printf '[project]\nname = "zoi-test"\nversion = "1.0"\nrequires-python = ">=3.8"\ndependencies = []\n' > "$P/pyproject.toml"
			(cd "$P" && "$U" lock --python "$(command -v python3)")
			grep -q 'name = "zoi-test"' "$P/uv.lock"
			for f in bash-completion/completions/uv elvish/lib/uv.elv fish/vendor_completions.d/uv.fish zsh/site-functions/_uv; do
				test -s "$ROOT/usr/share/$f"
			done
			rm -rf "$HOME"
		]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c 'import sys, uv; from importlib.metadata import version; assert version("uv") == sys.argv[1], version("uv")' "$VER"
		]],
		-- The backend's module and its uv-build program.
		build = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c 'import sys, uv_build; from importlib.metadata import version; assert version("uv_build") == sys.argv[1]' "$VER"
			"$ROOT/usr/bin/uv-build" --help >/dev/null
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
