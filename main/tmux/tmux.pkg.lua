local version = ZOI.VERSION or "3.8"
local sha512 = "8836978b4676d3d03d1eeedd7b6a55241eec400d44ab6b5a743fe053c52749a9f1d2cf32ef9b444e8ed8216c5577e2aecaa9663d2e693c4b95f6af638f21a872"
-- Upstream does not sign its releases; the release tarball is pinned by
-- hash, which matches Gentoo's Manifest (sha512).

metadata({
	name = "tmux",
	repo = "main",
	version = version,
	revision = "1",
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
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "tmux" },
		hints = { dnf = "tmux", pacman = "tmux" },
	},
	tags = { "c", "cli", "terminal", "multiplexer" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/tmux/tmux/releases/download/$VER/tmux-$VER.tar.gz" \
			-o "tmux-$VER.tar.gz"
		echo "$SHA512  tmux-$VER.tar.gz" | sha512sum -c -
		tar -xf "tmux-$VER.tar.gz"
	]],
		opts
	)
end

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
	cmd([[make -C "tmux-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("tmux-" .. version .. "/COPYING")
end

function test()
	cmd([["$ROOT/usr/bin/tmux" -V | grep -qx "tmux $VER"]], opts)
	return true
end
