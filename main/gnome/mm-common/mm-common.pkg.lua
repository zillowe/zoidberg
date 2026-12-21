local version = ZOI.VERSION or "1.0.8"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"302bea8b5b66d53e52a6f2ce2b999de228e86c74c1aa262687ab229cbc618f017dd94d1910e59dd205ede190bd0988767935dbdd3dadbda0b044b0fe9e76a344"
local series = version:match("^(%d+%.%d+)")

-- The shared build files of the GNOME C++ bindings (libsigc++, glibmm,
-- cairomm, pangomm, gtkmm): mm-common-prepare and mm-common-get, the
-- Autoconf macros, Meson helper scripts and the Doxygen tag files and tools
-- for their API references. Built as Arch Linux's mm-common without network
-- access (-Duse-network=false: the release tarball carries libstdc++'s
-- Doxygen tag file; Arch replaces it with a pinned GCC release's copy).
-- Doxygen and Graphviz (Arch Linux's dependencies) are only needed to build
-- the bindings' API references, so here they are optional: the recipes of
-- the bindings list them as build dependencies. Upstream's tests run in
-- test().

metadata({
	name = "mm-common",
	repo = "main/gnome",
	version = version,
	revision = "2",
	description = "Common build files of the GNOME C++ bindings",
	website = "https://gtkmm.gnome.org/",
	git = "https://gitlab.gnome.org/GNOME/mm-common",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniel Elstner, Murray Cumming, Kjell Ahlstedt and the mm-common contributors",
		website = "https://gitlab.gnome.org/GNOME/mm-common",
	},
	bins = { "mm-common-get", "mm-common-prepare" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "mm-common-prepare" },
		hints = { dnf = "mm-common", pacman = "mm-common", apt = "mm-common" },
	},
	tags = { "c++", "build-tool", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/mm-common/" .. series .. "/mm-common-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/mm-common/" .. series .. "/mm-common-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/perl",
			"zoi:@core/python",
		},
		optional = {
			"zoi:@core/doxygen:API references of the C++ bindings",
			"zoi:@main/graphviz:class diagrams in the API references",
		},
	},
})

local src = "mm-common-" .. version

function build()
	meson.setup(src, "build", { "-Duse-network=false" })
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux runs them; then the staged tools,
	-- macros, build scripts and tag files.
	meson.test("build")
	sh.run([[
		"$ROOT/usr/bin/mm-common-get" --version | grep -q "$VER"
		test -x "$ROOT/usr/bin/mm-common-prepare"
		test -f "$ROOT/usr/share/mm-common/doctags/libstdc++.tag"
		test -f "$ROOT/usr/share/aclocal/mm-common.m4"
		ls "$ROOT"/usr/share/mm-common/build/*.py >/dev/null
		pkg-config --with-path="$ROOT/usr/share/pkgconfig" --exists mm-common-libstdc++
	]], { VER = version })
	return true
end
