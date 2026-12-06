local version = ZOI.VERSION or "1.4.8"
local sha512 = "d148f0a5baef9a8818eb268ea403ff2850835617a00bee385b9666976f3432abeeb423c8380d1347a777dd7cb555d1a66df65fc4f8004ae97384f3511fa48bed"
-- Upstream publishes no source tarball or signature; this is GitHub's
-- archive of the v1.4.8 tag, as Arch Linux uses, pinned by hash. The file
-- matches Arch Linux's PKGBUILD (sha256).

metadata({
	name = "btop",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A monitor of system resources, bpytop ported to C++",
	website = "https://github.com/aristocratos/btop",
	git = "https://github.com/aristocratos/btop",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jakob P. Liljenberg (aristocratos)",
		website = "https://github.com/aristocratos/btop",
	},
	bins = { "btop" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "btop" },
		hints = { dnf = "btop", pacman = "btop" },
	},
	tags = { "cpp", "cli", "tui", "system-monitor" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					-- Generates the btop(1) man page from manpage.md.
					"zoi:@core/lowdown",
					"zoi:@core/make",
					"zoi:@core/tar",
					-- Arch Linux also lists rocm-smi-lib, but its headers are
					-- only used for a static ROCm build (RSMI_STATIC). The
					-- default build keeps GPU support and loads NVIDIA's NVML
					-- or AMD's librocm_smi64 with dlopen() at runtime, so it
					-- is left out (ROCm is not in Zoidberg).
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/aristocratos/btop/archive/v$VER/btop-$VER.tar.gz" \
			-o "btop-$VER.tar.gz"
		echo "$SHA512  btop-$VER.tar.gz" | sha512sum -c -
		tar -xf "btop-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- As Arch Linux: the default target (GPU support on x86_64).
	cmd(
		[[
		cd "btop-$VER"
		make -j"$(nproc)" all
	]],
		opts
	)
end

function package()
	-- Arch Linux also runs `make setcap` here; file capabilities do not
	-- survive in a Zoi archive, so they are set by the hooks below.
	cmd(
		[[
		cd "btop-$VER"
		make DESTDIR="$ROOT" PREFIX=/usr install
		test -s "$ROOT/usr/share/man/man1/btop.1"
	]],
		opts
	)

	zlicense("btop-" .. version .. "/LICENSE")
end

-- As Arch Linux (upstream's `make setcap`): perf counters and reading other
-- users' process details without running btop as root.
local set_caps = [[
	if ! setcap "cap_perfmon=+ep cap_dac_read_search=+ep" /usr/bin/btop; then
		echo "btop: could not set file capabilities on /usr/bin/btop" >&2
	fi
]]

hooks({
	post_install = { set_caps },
	post_upgrade = { set_caps },
})

function test()
	cmd([["$ROOT/usr/bin/btop" --version]], opts)
	return true
end
