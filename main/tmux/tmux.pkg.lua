local version = ZOI.VERSION or "3.8"
local sha512 = "8836978b4676d3d03d1eeedd7b6a55241eec400d44ab6b5a743fe053c52749a9f1d2cf32ef9b444e8ed8216c5577e2aecaa9663d2e693c4b95f6af638f21a872"
-- Upstream does not sign its releases; the release tarball is pinned by
-- hash, which matches Gentoo's Manifest (sha512).

metadata({
	name = "tmux",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Terminal multiplexer",
	website = "https://github.com/tmux/tmux/wiki",
	git = "https://github.com/tmux/tmux",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Nicholas Marriott and the tmux contributors",
		website = "https://github.com/tmux/tmux",
	},
	bins = { "tmux" },
	scope = "system",
	-- Portable: the host provides glibc, ncurses and libsystemd (their
	-- compat tables); libevent and libutempter are installed privately where
	-- they are missing. In user or project scope it goes into the store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "c", "cli", "terminal", "multiplexer" },
	sources = {
		{
			url = "https://github.com/tmux/tmux/releases/download/" .. version .. "/tmux-" .. version .. ".tar.gz",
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
					"zoi:@core/libevent",
					"zoi:@core/libutempter",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libevent",
			"zoi:@core/libutempter",
			"zoi:@core/ncurses",
			"zoi:@core/systemd:libs",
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
	-- runs autogen.sh first; the release tarball ships its configure).
	cmd(
		[[
		cd "tmux-$VER"
		./configure \
			--prefix=/usr \
			--enable-sixel \
			--enable-systemd \
			--enable-utempter
		make
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd([[make -C "tmux-$VER" DESTDIR="$DEST" install]], opts)

	zlicense("tmux-" .. version .. "/COPYING")
end

function test()
	-- The staged tmux starts a detached session on a server of its own, lists
	-- it, runs a command in it and stops the server.
	cmd(
		[=[
		T="$ROOT/usr/bin/tmux"
		"$T" -V | grep -qx "tmux $VER"
		# A short socket path (sockets are limited to about 108 bytes).
		d="$(mktemp -d /tmp/zoi-tmux.XXXXXX)"
		"$T" -S "$d/s" -f /dev/null new-session -d -s zoi 'sleep 30'
		test "$("$T" -S "$d/s" list-sessions -F '#{session_name}')" = zoi
		"$T" -S "$d/s" display-message -p -t zoi '#{session_windows}' | grep -qx 1
		"$T" -S "$d/s" kill-server
		rm -rf "$d"
	]=],
		opts
	)
	return true
end
