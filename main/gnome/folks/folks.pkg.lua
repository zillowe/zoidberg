local version = ZOI.VERSION or "0.15.12"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "db8d9d38e03eea7dd27f605af4582ad3b1b2bcf15bbb799d23b95f31e83372e14a9c935ca1c32d9ac60746bf4253f33154163d0ddd848407854441ba2bd094b9"
local series = version:match("^(%d+%.%d+)")

-- GNOME's people aggregation library (GNOME Contacts and Calls merge
-- contacts from several sources with it), as Arch Linux builds it: libfolks
-- with the evolution-data-server backend (libfolks-eds), the BlueZ (phone
-- book access) and oFono backends, the dummy backend for tests, the
-- folks-inspect and folks-import tools (readline), Sysprof profiling marks
-- (-Dprofiling=true), introspection data and the Vala APIs, with the commit
-- Arch Linux cherry-picks (patches/0001, from upstream's git). As Arch, no
-- Telepathy backend (-Dtelepathy_backend=false: Telepathy is not packaged)
-- and no documentation (-Ddocs=false, valadoc). Upstream's tests run in
-- test(); as in Arch Linux, their failures are reported but not fatal.
--   main: the libraries, backends, tools, typelibs and translations
--   dev:  headers, .so links, pkg-config files, GIRs and vapis

metadata({
	name = "folks",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to aggregate people into metacontacts",
	website = "https://wiki.gnome.org/Projects/Folks",
	git = "https://gitlab.gnome.org/GNOME/folks",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Philip Withnall, Niels De Graef and the folks contributors",
		website = "https://gitlab.gnome.org/GNOME/folks",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "folks-import", "folks-inspect" },
		dev = {},
	},
	sub_provides = {
		main = { "libfolks.so", "libfolks-dummy.so", "libfolks-eds.so" },
		dev = {},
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
			libs = { "libfolks.so.26", "libfolks-eds.so.26" },
			hints = { dnf = "folks", pacman = "folks", apt = "libfolks26" },
		},
	},
	tags = { "vala", "library", "contacts", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/folks/" .. series .. "/folks-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/folks/" .. series .. "/folks-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
		{ path = "patches/0001-Fix-broken-tests.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/readline",
					"zoi:@core/vala",
					"zoi:@main/gnome/evolution-data-server:dev",
					"zoi:@main/gnome/libgee:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
			"zoi:@main/python/python-dbusmock",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/readline",
					"zoi:@main/dconf",
					"zoi:@main/gnome/evolution-data-server",
					"zoi:@main/gnome/libgee",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/evolution-data-server:dev",
					"zoi:@main/gnome/folks",
					"zoi:@main/gnome/libgee:dev",
				},
			},
		},
	},
})

local src = "folks-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libfolks*.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i ../0001-Fix-broken-tests.patch]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddocs=false",
			"-Dprofiling=true",
			"-Dtelepathy_backend=false",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (not fatal, as Arch Linux's check()), then the
		-- staged libraries, backends and tools.
		main = [[
			meson test -C build --print-errorlogs -t 4 || echo "folks: some upstream tests failed (not fatal, as in Arch Linux)"
			for l in folks folks-dummy folks-eds; do
				ls "$ROOT"/usr/lib/lib$l.so.* >/dev/null
			done
			for b in bluez dummy eds ofono key-file; do
				ls "$ROOT"/usr/lib/folks/*/backends/$b/*.so >/dev/null
			done
			if ls "$ROOT"/usr/lib/folks/*/backends/telepathy >/dev/null 2>&1; then
				exit 1
			fi
			test -x "$ROOT/usr/bin/folks-inspect"
			test -s "$ROOT/usr/lib/girepository-1.0/Folks-0.7.typelib"
		]],
		dev = [[
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion folks)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion folks-eds)" = "$VER"
			ls "$ROOT"/usr/share/vala/vapi/folks.vapi >/dev/null
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
