local version = ZOI.VERSION or "20260511"
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- OpenPrinting's dated snapshot of the database (foomatic-db-4.0-<date>),
-- pinned by Fedora's sources file (sha512). OpenPrinting publishes no
-- signature; Arch Linux builds a git commit (no published hash).
local sha512 =
	"c7134c450392d410c580699cdc258ddf79232d212f4f20ddaf1c9ce6a0468840c2b0c51850b088038ead57d91a4379ebd958e18d1300fb1adca8f12dd123a288"

-- Foomatic's database: what OpenPrinting knows about printers, drivers
-- and their options (XML), from which foomatic-db-engine generates PPD
-- files, and the PostScript PPD files printer manufacturers publish under
-- free licenses. Built as Arch Linux builds its foomatic-db pkgbase (two
-- configurations of the same tree): the XML database without obsolete
-- drivers or drivers without a command line, uncompressed and not linked
-- into CUPS; and the manufacturer PPDs, compressed and offered to CUPS
-- (/usr/share/cups/model/foomatic-db-ppds). As Arch Linux, the hpijs
-- driver entries are removed (HPLIP no longer ships hpijs). The non-free
-- PPDs (Arch's foomatic-db-nonfree) are not packaged.
-- Differences from Arch Linux: Fedora's snapshot (2026-05-11) instead of
-- Arch's later git commit.
-- Split as Arch Linux's pkgbase:
--   main: the XML database, schemas and documentation [foomatic-db]
--   ppds: the manufacturer PPD files [foomatic-db-ppds]

metadata({
	name = "foomatic-db",
	repo = "main",
	version = version,
	revision = "1",
	description = "Foomatic's database of printers, drivers and driver options",
	website = "https://openprinting.github.io/projects/02-foomatic/",
	git = "https://github.com/OpenPrinting/foomatic-db",
	license = "GPL-2.0-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "OpenPrinting",
		website = "https://openprinting.github.io/",
	},
	sub_packages = { "main", "ppds" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		ppds = {},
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
			hints = { dnf = "foomatic-db", pacman = "foomatic-db", apt = "foomatic-db" },
		},
		ppds = {
			hints = { dnf = "foomatic-db-ppds", pacman = "foomatic-db-ppds", apt = "foomatic-db-compressed-ppds" },
		},
	},
	tags = { "printing", "cups", "ppd", "data" },
	sources = {
		{
			-- Upstream deletes old snapshots.
			url = {
				"https://www.openprinting.org/download/foomatic/foomatic-db-4.0-" .. version .. ".tar.gz",
				"https://src.fedoraproject.org/repo/pkgs/rpms/foomatic-db/foomatic-db-4.0-" .. version .. ".tar.gz/sha512/"
					.. sha512
					.. "/foomatic-db-4.0-"
					.. version
					.. ".tar.gz",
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
					"zoi:@core/bash",
					"zoi:@core/coreutils",
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/perl",
					-- its /usr/share/cups/model, where the PPDs are offered
					"zoi:@main/cups",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				optional = {
					"zoi:@main/foomatic-db:ppds:for the manufacturers' PostScript PPD files",
					"zoi:@main/foomatic-db-engine:to generate PPD files from the database",
				},
			},
			ppds = {},
		},
	},
	test = {
		required = {
			"zoi:@core/perl/xml-parser",
		},
	},
})

local src = "foomatic-db-" .. version

function prepare()
	-- Arch Linux's two trees, configured differently.
	sh.run(
		[[
		rm -rf db-tree ppds-tree
		cp -a "$SRC" db-tree
		cp -a "$SRC" ppds-tree
		for t in db-tree ppds-tree; do
			# As Arch Linux: no hpijs entries (FS#77101).
			find "$t" -type f -name 'hpijs*' -exec rm -vf {} +
		done
	]],
		{ SRC = src }
	)
end

function build()
	sh.run([[
		cd db-tree
		./configure --prefix=/usr --disable-gzip-ppds --disable-ppds-to-cups \
			--with-drivers=NOOBSOLETES,NOEMPTYCMDLINE
		cd ../ppds-tree
		./configure --prefix=/usr
	]])
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		sh.run([[
			make -C db-tree DESTDIR="$ROOT" install
			install -Dm644 db-tree/USAGE db-tree/README -t "$ROOT/usr/share/doc/foomatic-db/"
			install -Dm644 "$ROOT/usr/share/foomatic/db/source/PPD/Kyocera/ReadMe.htm" \
				"$ROOT/usr/share/doc/foomatic-db/Kyocera/ReadMe.htm"
		]])
		-- What Arch Linux leaves to foomatic-db-ppds.
		files.remove({ "usr/share/foomatic/db/source/PPD" })
	elseif sub == "ppds" then
		sh.run([[make -C ppds-tree DESTDIR="$ROOT" install]])
		-- What Arch Linux leaves to foomatic-db.
		files.remove({
			"usr/share/foomatic/db/oldprinterids",
			"usr/share/foomatic/db/source/driver",
			"usr/share/foomatic/db/source/opt",
			"usr/share/foomatic/db/source/printer",
			"usr/share/foomatic/xmlschema",
			"usr/share/foomatic/db/source/PPD/Kyocera/ReadMe.htm",
		})
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The database's XML is well formed (a sample of each kind), no
		-- hpijs driver is left, and the PPDs are not here.
		main = [[
			db="$ROOT/usr/share/foomatic/db/source"
			for d in driver opt printer; do
				test -n "$(ls "$db/$d"/*.xml | head -n1)"
			done
			for f in $(ls "$db"/driver/*.xml | head -n 20) $(ls "$db"/printer/*.xml | head -n 20); do
				perl -MXML::Parser -e 'XML::Parser->new->parsefile($ARGV[0])' "$f"
			done
			test ! -e "$db/driver/hpijs.xml"
			test ! -e "$db/PPD"
		]],
		-- The manufacturer PPDs are offered to CUPS and are PPD files.
		ppds = [[
			test -d "$ROOT/usr/share/foomatic/db/source/PPD"
			# An absolute link, which dangles in the staged root.
			test "$(readlink "$ROOT/usr/share/cups/model/foomatic-db-ppds")" = /usr/share/foomatic/db/source/PPD
			p="$(find -L "$ROOT/usr/share/foomatic/db/source/PPD" -name '*.ppd*' | head -n1)"
			test -n "$p"
			case "$p" in
			*.gz) zcat "$p" | head -n1 | grep -q '^\*PPD-Adobe' ;;
			*) head -n1 "$p" | grep -q '^\*PPD-Adobe' ;;
			esac
			test ! -d "$ROOT/usr/share/foomatic/db/source/printer"
		]],
	}
	sh.run(checks[sub])
	return true
end
