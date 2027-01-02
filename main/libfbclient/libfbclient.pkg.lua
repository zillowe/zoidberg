local version = ZOI.VERSION or "5.0.5"
-- Firebird's build number of this release, part of its tarball's name.
local build_no = "2084"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Firebird's release source tarball, pinned by hash. Arch Linux builds the
-- same release from the git tag.
-- Firebird does not sign its releases.
local sha512 =
	"bc2f936e681e500acd015364352007a1ee884faf4afeae37b5e157f514967116a3ac4079a6fcc878298ae1507fa18380218e4e64fc6483a57b68bca071739d76"

-- Arch Linux's libfbclient: Firebird's client library, built from the full
-- Firebird tree (the build bootstraps the engine), with only the client
-- installed. As Arch Linux, the system editline (libedit), libtommath and
-- libtomcrypt replace the bundled copies, which are deleted first; the
-- bundled re2 and decNumber stay (linked in statically). The server, its
-- configuration, plugins, ICU collations, examples and documentation are
-- left out: Fedora's firebird package has them, nothing in the desktop
-- needs a Firebird server. Built without LTO, as Arch Linux (Firebird
-- crashes when built with it). Qt's Firebird/InterBase SQL drivers
-- (@main/kde/qt6/base:ibase, @main/kde/qt5/base:ibase) link it.
--   main: libfbclient.so.2, libib_util.so and the message file
--   dev:  the headers, the .so link and fb_config

metadata({
	name = "libfbclient",
	repo = "main",
	version = version,
	revision = "1",
	-- Without the registry's flags for link-time optimisation.
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "Client library for the Firebird SQL database",
	website = "https://www.firebirdsql.org/",
	git = "https://github.com/FirebirdSQL/firebird",
	license = "Interbase-1.0 AND MPL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Firebird Project",
		website = "https://www.firebirdsql.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = { "fb_config" },
	},
	sub_provides = {
		main = { "libfbclient.so", "libib_util.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- The whole Firebird tree is built (and its engine bootstrapped)
		-- for the client library.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libfbclient.so.2" },
			hints = { dnf = "libfbclient2", pacman = "libfbclient", apt = "libfbclient2" },
		},
	},
	tags = { "c++", "library", "database", "sql", "firebird" },
	sources = {
		{
			url = "https://github.com/FirebirdSQL/firebird/releases/download/v"
				.. version
				.. "/Firebird-"
				.. version
				.. "."
				.. build_no
				.. "-0-source.tar.xz",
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/icu",
					"zoi:@core/libedit",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/unzip",
					"zoi:@core/zlib",
					"zoi:@main/libtomcrypt:dev",
					"zoi:@main/libtommath:dev",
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
					"zoi:@main/libtommath",
				},
			},
			dev = {
				required = {
					"zoi:@core/bash",
					"zoi:@main/libfbclient",
				},
			},
		},
	},
})

local src = "Firebird-" .. version .. "." .. build_no .. "-0-source"
local out = src .. "/gen/Release/firebird"
local dev_files = { "usr/include", "usr/lib/libfbclient.so", "usr/bin" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# The system libraries instead of the bundled copies (as Arch Linux).
			rm -rf extern/editline extern/libtommath extern/libtomcrypt extern/zlib
			autoreconf -vfi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--without-fbsbin",
			"--without-fbconf",
			"--without-fbdoc",
			"--without-fbsample",
			"--without-fbsample-db",
			"--without-fbintl",
			"--without-fbmisc",
			"--without-fbhelp",
			"--without-fbsecure-db",
			"--with-fbmsg=/usr/share/firebird",
			"--without-fblog",
			"--without-fbglock",
			"--without-fbplugins",
			"--without-fbtzdata",
			"--with-system-editline",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Arch Linux's selection from Firebird's build tree.
	sh.run(
		[[
		install -d "$ROOT/usr/bin" "$ROOT/usr/share/firebird"
		cp -R "$OUT/lib" "$OUT/include" "$ROOT/usr/"
		rm -f "$ROOT"/usr/lib/libdecFloat.a "$ROOT"/usr/lib/libedit.a "$ROOT"/usr/lib/libre2.a
		install -m644 "$OUT"/*.msg "$ROOT/usr/share/firebird/"
		install -m755 "$OUT/bin/fb_config" "$ROOT/usr/bin/"
	]],
		{ OUT = out }
	)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/doc/license/README.license.usage.txt", "LICENSE")
	zlicense(src .. "/doc/license/IDPL.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged client library exports the ISC API and the OO API's
		-- entry point, links the system libtommath, and its message file
		-- is in place.
		main = [[
			lib="$ROOT/usr/lib/libfbclient.so.2"
			test -e "$lib"
			test -e "$ROOT/usr/lib/libfbclient.so.$VER"
			nm -D "$lib" | grep -q ' T isc_attach_database$'
			nm -D "$lib" | grep -q ' T fb_get_master_interface$'
			readelf -d "$lib" | grep -q 'libtommath'
			test -e "$ROOT/usr/lib/libib_util.so"
			test -s "$ROOT/usr/share/firebird/firebird.msg"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/ibase.h"
			test -f "$ROOT/usr/include/firebird/Interface.h"
			test -L "$ROOT/usr/lib/libfbclient.so"
			"$ROOT/usr/bin/fb_config" --libs | grep -q 'fbclient'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
