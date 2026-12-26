local version = ZOI.VERSION or "0.17.8"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's source tarball (the source.tar.gz asset of the 0.17.8 GitHub
-- release, made by its release tooling from the tag). The hash is the one
-- upstream publishes beside it (source.tar.gz.sha256), which is also the
-- digest GitHub lists for the asset. Upstream does not sign it.
local sha256 = "82306349ee9bd3229e85bc2f9f506a4ddb792da614584b84e0d8b28663b3157e"

-- Built as Arch Linux builds it, with maturin and --all-features: the ruff
-- command on the system jemalloc, with completions for bash, elvish, fish,
-- nushell and zsh, and the Python module (python-ruff) from the same
-- build; upstream's tests of the ruff crate in test(), skipping the one Arch
-- skips. The crates are fetched (pinned by Cargo.lock) in prepare(), so the
-- build is offline.
-- Split as Arch Linux: main (ruff and its completions) and python (the
-- `ruff` Python module, finding the main package's ruff).

metadata({
	name = "ruff",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Extremely fast Python linter and code formatter, written in Rust",
	website = "https://docs.astral.sh/ruff/",
	git = "https://github.com/astral-sh/ruff",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Astral Software Inc. and the Ruff contributors",
		website = "https://github.com/astral-sh/ruff",
	},
	bins = { "ruff" },
	sub_packages = { "main", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ruff" },
		python = {},
	},
	scope = "system",
	-- System scope only, as the other split packages: the Python
	-- sub-package installs into the system site-packages.
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- An LTO build with one code unit per crate, then the ruff crate built
		-- again for its tests: too slow, and too much memory for the link, on
		-- the default 2 vCPUs and 8 GB.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
	},
	types = { "source" },
	sub_compat = {
		main = {
			commands = { "ruff" },
			hints = { dnf = "ruff", pacman = "ruff" },
		},
		python = {
			hints = { pacman = "python-ruff" },
		},
	},
	tags = { "rust", "python", "linter", "formatter", "cli" },
	sources = {
		{
			url = "https://github.com/astral-sh/ruff/releases/download/" .. version .. "/source.tar.gz",
			name = "ruff-" .. version .. "-source.tar.gz",
			sha256 = sha256,
			-- Unpacked into its own directory: the tarball's top-level
			-- directory is found in the steps below.
			extract = "ruff-src",
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/jemalloc",
					"zoi:@core/maturin",
					"zoi:@core/python",
					"zoi:@core/python/installer",
					"zoi:@core/rust",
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
					"zoi:@core/jemalloc",
				},
			},
			python = {
				required = {
					"zoi:@core/python",
					"zoi:@main/ruff",
				},
			},
		},
	},
})

-- The variables every step needs: the source directory (the only one in
-- ruff-src), the crates fetched into the build directory, and Arch Linux's
-- release profile (thin LTO, one codegen unit, debug information kept for
-- the debug sub-package, Zoi strips) and system jemalloc.
local build_env = [[
	TOP="$PWD"
	SRC="$(find "$PWD/ruff-src" -mindepth 1 -maxdepth 1 -type d)"
	test -f "$SRC/Cargo.lock"
	export CARGO_HOME="$PWD/cargo-home"
	export CARGO_PROFILE_RELEASE_DEBUG=2
	export CARGO_PROFILE_RELEASE_STRIP=false
	export CARGO_PROFILE_RELEASE_LTO=thin
	export CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1
	export CARGO_PROFILE_RELEASE_OPT_LEVEL=3
	export CFLAGS="${CFLAGS:-} -ffat-lto-objects"
	export JEMALLOC_OVERRIDE=/usr/lib/libjemalloc.so
	export CARGO_FEATURE_UNPREFIXED_MALLOC_ON_SUPPORTED_PLATFORMS=1
	TRIPLE="$(rustc -vV | sed -n 's/host: //p')"
]]

function prepare()
	-- Every crate of Cargo.lock (for all targets: maturin resolves them
	-- itself), fetched once for every sub-package's run.
	once.run("prepared", function()
		sh.run(build_env .. [[
			cd "$SRC"
			cargo fetch --locked
		]])
	end)
end

function build()
	once.run("built", function()
		sh.run(build_env .. [[
			export CARGO_NET_OFFLINE=true
			cd "$SRC"
			maturin build --locked --release --all-features --target "$TRIPLE" --compatibility linux
			mkdir -p completions
			for shell in bash elvish fish nushell zsh; do
				"target/$TRIPLE/release/ruff" generate-shell-completion "$shell" > "completions/$shell"
			done
			install -m644 LICENSE "$TOP/LICENSE.ruff"
		]])
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	local scripts = {
		main = [[
			install -Dm755 "target/$TRIPLE/release/ruff" "$ROOT/usr/bin/ruff"
			install -Dm644 completions/bash "$ROOT/usr/share/bash-completion/completions/ruff"
			install -Dm644 completions/elvish "$ROOT/usr/share/elvish/lib/ruff.elv"
			install -Dm644 completions/fish "$ROOT/usr/share/fish/vendor_completions.d/ruff.fish"
			install -Dm644 completions/nushell "$ROOT/usr/share/nushell/vendor/autoload/ruff.nu"
			install -Dm644 completions/zsh "$ROOT/usr/share/zsh/site-functions/_ruff"
			install -Dm644 -t "$ROOT/usr/share/doc/ruff" README.md
		]],
		-- The wheel carries the ruff binary too; it comes from main.
		python = [[
			python -m installer --destdir="$ROOT" target/wheels/ruff-"$VER"-*.whl
			rm -r "$ROOT/usr/bin"
		]],
	}
	sh.run(build_env .. [[
		cd "$SRC"
	]] .. scripts[sub], { VER = version })

	-- Copied out of the source directory, whose name is only known in the
	-- shell, by build().
	zlicense("LICENSE.ruff")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests of the ruff crate (as Arch's check()), then the
		-- staged ruff: the version, a lint finding an unused import and
		-- fixing it, and the formatter.
		main = [[
			export CARGO_NET_OFFLINE=true
			skip="--skip display_default_settings"
			# Root can read files of mode 000.
			if [ "$(id -u)" = 0 ]; then
				skip="$skip --skip unreadable_dir --skip unreadable_files --skip unreadable_pyproject_toml"
			fi
			(cd "$SRC" && cargo test -p ruff --frozen --all-features -- $skip)

			R="$ROOT/usr/bin/ruff"
			T="$(mktemp -d "$PWD/ruff-test.XXXXXX")"
			"$R" --version | grep -qF "ruff $VER"
			printf 'import os\n' > "$T/a.py"
			! "$R" check --no-cache --isolated "$T/a.py" >"$T/out"
			grep -q F401 "$T/out"
			"$R" check --no-cache --isolated --fix "$T/a.py"
			test ! -s "$T/a.py"
			printf 'x = {  "a":1 }\n' > "$T/b.py"
			"$R" format --no-cache --isolated "$T/b.py"
			test "$(cat "$T/b.py")" = 'x = {"a": 1}'
			for f in bash-completion/completions/ruff elvish/lib/ruff.elv fish/vendor_completions.d/ruff.fish nushell/vendor/autoload/ruff.nu zsh/site-functions/_ruff; do
				test -s "$ROOT/usr/share/$f"
			done
			rm -rf "$T"
		]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c 'import sys, ruff; from importlib.metadata import version; assert version("ruff") == sys.argv[1], version("ruff")' "$VER"
		]],
	}
	sh.run(build_env .. checks[sub], { VER = version })
	return true
end
