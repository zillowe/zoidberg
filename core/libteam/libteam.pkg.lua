local version = ZOI.VERSION or "1.32"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no release tarball, so this is GitHub's archive of the
-- v1.32 tag (Arch Linux builds the same tag from git). Upstream signs
-- nothing; Alpine Linux is still at 1.31, and this hash matches Gentoo's
-- Manifest.
local sha512 =
	"38a0926f22733000dedb5669e8ba29bd9bce61b00dbdc713220eee520e10ce6eb979b02408f785463cd7b61ff3e57a78b43ed6baffb305e63a0fab0883493507"

-- Built as Arch Linux builds it: libteam, libteamdctl (which
-- NetworkManager's team support uses), teamd with its D-Bus and ZeroMQ
-- control interfaces, teamdctl and teamnl, the teamd@ unit and D-Bus policy,
-- and the Doxygen API reference in the docs sub-package (Arch's
-- libteam-docs). Arch Linux lists Graphviz for it, but upstream's Doxyfile
-- draws no graphs (HAVE_DOT = NO), so it is not needed. Not built: the
-- Python bindings (Arch builds none either).

metadata({
	name = "libteam",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library and daemon for controlling team network devices",
	website = "https://libteam.org/",
	git = "https://github.com/jpirko/libteam",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jiri Pirko",
		website = "https://libteam.org/",
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "bond2team", "teamd", "teamdctl", "teamnl" },
		docs = {},
	},
	sub_provides = {
		main = { "libteam.so", "libteamdctl.so" },
		docs = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libteam.so.5", "libteamdctl.so.0" },
			hints = { dnf = "libteam", pacman = "libteam", apt = "libteam5" },
		},
	},
	tags = { "c", "library", "daemon", "network", "linux" },
	sources = {
		{
			url = "https://github.com/jpirko/libteam/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "libteam-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/dbus",
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/jansson",
					"zoi:@core/libdaemon",
					"zoi:@core/libnl",
					"zoi:@core/libtool",
					"zoi:@core/linux-api-headers",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zeromq",
					-- libzmq.pc requires its pkg-config file
					"zoi:@main/openpgm:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					-- bond2team is a shell script.
					"zoi:@core/bash",
					"zoi:@core/dbus",
					"zoi:@core/glibc",
					"zoi:@core/jansson",
					"zoi:@core/libdaemon",
					"zoi:@core/libnl",
					"zoi:@core/zeromq",
				},
			},
			docs = {},
		},
	},
})

local src = "libteam-" .. version

function prepare()
	-- The tag archive has no configure script.
	once.run("prepared", function()
		sh.run([[cd "$SRC" && NOCONFIGURE=1 ./autogen.sh]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--libexecdir=/usr/lib",
			"--disable-static",
			"--enable-dbus",
			"--enable-zmq",
		})
		autotools.as_needed(src)
		-- As Arch Linux: the API reference too (doc/api).
		autotools.make(src, { "all", "html" })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "docs" then
		-- As Arch Linux's libteam-docs.
		sh.run(
			[[
			install -d "$ROOT/usr/share/doc/libteam"
			cp -a "$SRC/doc/api" "$ROOT/usr/share/doc/libteam/"
		]],
			{ SRC = src }
		)
		zlicense(src .. "/COPYING")
		return
	end
	autotools.install(src)
	-- As Arch Linux: the teamd@ unit and the D-Bus policy, from upstream's
	-- tree (make install does not install them).
	sh.run(
		[[
		find "$ROOT/usr/lib" -name '*.la' -delete
		install -Dm644 -t "$ROOT/usr/lib/systemd/system" "$SRC/teamd/redhat/systemd/teamd@.service"
		install -Dm644 -t "$ROOT/usr/share/dbus-1/system.d" "$SRC/teamd/dbus/teamd.conf"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[test -s "$ROOT/usr/share/doc/libteam/api/index.html"]])
		return true
	end
	-- Upstream's checks (as Arch Linux runs them), then the staged tools;
	-- teamd itself needs a team device and CAP_NET_ADMIN.
	autotools.check(src)
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/teamd" --version 2>&1 | grep -F "$VER"
		readelf -d "$ROOT/usr/bin/teamd" | grep -q 'libzmq'
		readelf -d "$ROOT/usr/bin/teamd" | grep -q 'libdbus-1'
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libteam libteamdctl
		test -f "$ROOT/usr/lib/systemd/system/teamd@.service"
	]],
		{ VER = version }
	)
	return true
end
