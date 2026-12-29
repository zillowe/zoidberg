local version = ZOI.VERSION or "1.4.8"
local sha512 = "d148f0a5baef9a8818eb268ea403ff2850835617a00bee385b9666976f3432abeeb423c8380d1347a777dd7cb555d1a66df65fc4f8004ae97384f3511fa48bed"
-- Upstream publishes no source tarball or signature; this is GitHub's
-- archive of the v1.4.8 tag, as Arch Linux uses, pinned by hash. The file
-- matches Arch Linux's PKGBUILD (sha256).

metadata({
	name = "btop",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A monitor of system resources, bpytop ported to C++",
	title = "btop++",
	long_description = [[
btop++ shows in the terminal what the processor, memory, disks, network and processes of the computer are doing, with graphs.

- Filters and sorts processes, and shows them as a tree
- Shows the details of one process
- Sends signals to processes, for example to end them
- Is used with the keyboard or the mouse
- Has a menu for its options, and themes
]],
	screenshots = {
		{ url = "https://raw.githubusercontent.com/aristocratos/btop/v" .. version .. "/Img/normal.png", caption = "Processor, memory, disks, network and processes" },
		{ url = "https://raw.githubusercontent.com/aristocratos/btop/v" .. version .. "/Img/options-menu.png", caption = "The menu with the options" },
	},
	categories = { "system" },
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
	-- Portable: it needs only glibc and the GCC runtime, which the host
	-- provides (their compat tables). In user or project scope it goes into
	-- the store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "cpp", "cli", "tui", "system-monitor" },
	sources = {
		{
			url = "https://github.com/aristocratos/btop/archive/v" .. version .. "/btop-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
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

-- Where package() stages files: the system root in system scope; in user or
-- project scope the package's store directory (Zoi puts shims in front of
-- the programs there).
local function stage_root()
	if ZOI.scope == "system" then
		return LOCATION.ROOT
	end
	return LOCATION.PKGSTORE
end

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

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
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	-- Arch Linux also runs `make setcap` here; file capabilities do not
	-- survive in a Zoi archive, so they are set by the hooks below.
	cmd(
		[[
		cd "btop-$VER"
		make DESTDIR="$DEST" PREFIX=/usr install
		test -s "$DEST/usr/share/man/man1/btop.1"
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
	-- btop is interactive; the staged btop reports its version, and its themes
	-- and desktop entry are installed.
	cmd(
		[=[
		"$ROOT/usr/bin/btop" --version | grep -qF "$VER"
		test "$(ls "$ROOT"/usr/share/btop/themes/*.theme | wc -l)" -gt 5
		test -f "$ROOT/usr/share/applications/btop.desktop"
	]=],
		opts
	)
	return true
end
