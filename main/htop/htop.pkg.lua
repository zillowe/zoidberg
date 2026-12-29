local version = ZOI.VERSION or "3.5.3"
local sha512 = "54def5519eb63493740542012f29d3e9f31d58d9438fae63ac59cfb2d9bcab2139505130466ccdf4447217f0ac076234ef4e1c4eb760a502ee1aa5fedf02cb19"
-- Upstream signs its git tags but not the release tarball; the tarball is
-- pinned by hash, which matches Gentoo's Manifest (sha512).

metadata({
	name = "htop",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Interactive process viewer",
	title = "htop",
	long_description = [[
htop shows the running processes in the terminal, with meters for the processor, memory and load. The list scrolls, so all processes and their whole command lines can be seen.

- Searches, filters and sorts processes, and shows them as a tree
- Ends processes or changes their priority, without typing their number
- Is used with the keyboard or the mouse
- Lets the meters and columns be chosen in its setup screen
]],
	screenshots = {
		{ url = "https://raw.githubusercontent.com/htop-dev/htop/" .. version .. "/docs/images/screenshot.png", caption = "The list of processes" },
	},
	categories = { "system" },
	website = "https://htop.dev/",
	git = "https://github.com/htop-dev/htop",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hisham Muhammad and the htop contributors",
		website = "https://htop.dev/",
	},
	bins = { "htop" },
	scope = "system",
	-- Portable: the host provides glibc, ncurses and libcap (their compat
	-- tables); libnl is installed privately where it is missing. In user or
	-- project scope it goes into the store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "c", "cli", "monitoring", "process" },
	sources = {
		{
			url = "https://github.com/htop-dev/htop/releases/download/" .. version .. "/htop-" .. version .. ".tar.xz",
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
					"zoi:@core/libcap",
					"zoi:@core/libnl",
					-- Headers only; libsensors is loaded with dlopen().
					"zoi:@core/lm_sensors",
					"zoi:@core/make",
					"zoi:@core/ncurses",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libcap",
			-- Loaded with dlopen() for delay accounting, as Arch requires it.
			"zoi:@core/libnl",
			"zoi:@core/ncurses",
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

-- Where the programs find libraries Zoi installed privately, relative to
-- them (Zoi before 1.31 does not define ZOI.PRIVATE_RPATH).
local private_rpath = ZOI.PRIVATE_RPATH or "$ORIGIN/../lib/zoi-private"

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = {
		VER = version,
		-- GNU ld writes LD_RUN_PATH into programs linked without an -rpath of
		-- their own, as it is: no shell or make expands the $ORIGIN in it.
		LD_RUN_PATH = private_rpath,
	},
}

function build()
	-- Options follow Arch Linux's PKGBUILD (which builds the git tag and so
	-- runs autoreconf first; the release tarball ships its configure),
	-- without --enable-openvz and --enable-vserver, which htop's configure
	-- no longer has (they only produce warnings), and without Arch's
	-- "-arch" version suffix.
	cmd(
		[[
		cd "htop-$VER"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--enable-affinity \
			--enable-capabilities \
			--enable-delayacct \
			--enable-sensors \
			--enable-unicode
		make
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd([[make -C "htop-$VER" DESTDIR="$DEST" install]], opts)

	zlicense("htop-" .. version .. "/COPYING")
end

function test()
	-- htop is interactive; the staged htop reports its version, and its man
	-- page and desktop entry are installed.
	cmd(
		[=[
		"$ROOT/usr/bin/htop" --version | grep -q "htop $VER"
		test -f "$ROOT/usr/share/man/man1/htop.1"
		test -f "$ROOT/usr/share/applications/htop.desktop"
	]=],
		opts
	)
	return true
end
