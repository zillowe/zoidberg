local version = ZOI.VERSION or "1.19.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset, with its generated
-- configure script and the built manual page); the hash matches Fedora's
-- sources file (sha512). Upstream signs nothing (Arch Linux builds the
-- git tag).
local sha512 =
	"423b37071f8da7be4bb17d8968a6d5e063dbf4cd8e07319bfba4b016711221cc25396d28b7b51b70712764a3421abe58f85e699df537cec27c64ec32e125e0e5"

-- IBus's table engine, the framework of the table-based input methods
-- (Cangjie, Wubi, Array, ... in @main/ibus/table-chinese), as Fedora
-- builds it: the Python engine and setup tool (GTK 4, or GTK 3 where GTK 4
-- is missing), ibus-table-createdb with its manual page (shipped built in
-- the tarball: docbook2man is not needed), in /usr/lib/ibus. Arch Linux
-- also depends on pyenchant and an English aspell dictionary; nothing in
-- the engine needs them (Fedora leaves them out). The sound on errors
-- (simpleaudio) is not packaged. Upstream's test suite types with the
-- tables of @main/ibus/table-chinese, which is built on this package, so
-- test() runs the it_util doctests (as Fedora's %check does) and checks
-- the staged files.
-- Split into main and dev (the pkg-config file table packages build with;
-- Fedora's ibus-table-devel).

metadata({
	name = "table",
	repo = "main/ibus",
	version = version,
	revision = "1",
	description = "The Table engine for IBus platform",
	website = "https://github.com/mike-fabian/ibus-table",
	git = "https://github.com/mike-fabian/ibus-table",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mike Fabian, Yu Yuwei, Caius Chance and the ibus-table contributors",
		website = "https://github.com/mike-fabian/ibus-table",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ibus-table-createdb" },
		dev = {},
	},
	replaces = { "@main/ibus-table<=1.19.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "ibus-table-createdb" },
			hints = { dnf = "ibus-table", pacman = "ibus-table", apt = "ibus-table" },
		},
		dev = {
			hints = { dnf = "ibus-table-devel", pacman = "ibus-table" },
		},
	},
	tags = { "python", "input-method", "i18n", "chinese" },
	sources = {
		{
			url = "https://github.com/mike-fabian/ibus-table/releases/download/"
				.. version
				.. "/ibus-table-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gettext",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/ibus:dev",
					-- The it_util doctests in test().
					"zoi:@main/gnome/gtk4",
					"zoi:@main/ibus:libibus",
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/python",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/ibus",
					"zoi:@main/ibus:libibus",
					"zoi:@main/python/pygobject",
				},
			},
			dev = {
				required = {
					"zoi:@main/ibus/table",
				},
			},
		},
	},
})

local src = "ibus-table-" .. version
local dev_files = { "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			PYTHON=python3 ./configure --prefix=/usr \
				--libexecdir=/usr/lib/ibus \
				--disable-static
		]],
			{ SRC = src }
		)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The it_util doctests (as Fedora's %check), then the staged engine,
		-- table compiler, manual page and component.
		main = [[
			(cd "$SRC/engine" && python3 it_util.py -v)
			test -x "$ROOT/usr/lib/ibus/ibus-engine-table"
			test -x "$ROOT/usr/lib/ibus/ibus-setup-table"
			# A shell script, with configure's variables.
			grep -qx 'prefix=/usr' "$ROOT/usr/bin/ibus-table-createdb"
			grep -qF '${prefix}/share/ibus-table/engine/tabcreatedb.py' "$ROOT/usr/bin/ibus-table-createdb"
			grep -q '/usr/lib/ibus/ibus-engine-table' "$ROOT/usr/share/ibus/component/table.xml"
			test -s "$ROOT/usr/share/ibus-table/engine/tabcreatedb.py"
			ls "$ROOT"/usr/share/man/man1/ibus-table-createdb.1* >/dev/null
			test -f "$ROOT/usr/share/glib-2.0/schemas/org.freedesktop.ibus.engine.table.gschema.xml"
		]],
		dev = [[
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion ibus-table)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
