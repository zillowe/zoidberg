local version = ZOI.VERSION or "0.6.3"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"3c4a55f555596b2a6bf6af66c497679226e7b40625ac16832150488311cba7f9fc523435eea5837262a5517f5c09c4c0e07fe4a2cf02184d4027609c26e4bc0c"
-- Upstream's releases are not signed. The hash matches Arch Linux's
-- PKGBUILD and Fedora's sources file (sha512).

-- As Arch Linux builds it (with Linux From Scratch's man page patch, the
-- build system regenerated): install-catalog, sgmlwhich, sgml.conf and the
-- ISO 8879 and XML entity sets that the SGML DocBook DTDs use.
--
-- Arch Linux's install scripts register each SGML package's catalog in
-- the centralized catalogs under /etc/sgml (install-catalog --add). Zoi
-- has no per-package install scripts for that, and the catalogs are not
-- registered: docbook-utils' jw, which the docbook2* programs run, uses
-- every catalog under /usr/share/sgml when there is no centralized
-- catalog, and other programs take SGML_CATALOG_FILES.

metadata({
	name = "sgml-common",
	repo = "core",
	version = version,
	revision = "1",
	description = "Tools for maintaining centralized SGML catalogs",
	website = "https://sourceware.org/docbook-tools/",
	license = "GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Eric Bischoff and the docbook-tools contributors",
		website = "https://sourceware.org/docbook-tools/",
	},
	bins = { "install-catalog", "sgmlwhich" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "install-catalog" },
		hints = { dnf = "sgml-common", pacman = "sgml-common", apt = "sgml-base" },
	},
	tags = { "sgml", "docbook", "documentation" },
	sources = {
		{
			url = {
				"https://sourceware.org/pub/docbook-tools/new-trials/SOURCES/sgml-common-" .. version .. ".tgz",
				"https://www.sourceware.org/pub/docbook-tools/new-trials/SOURCES/sgml-common-"
					.. version
					.. ".tgz",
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
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
		},
	},
})

local src = "sgml-common-" .. version

function prepare()
	sh.run(
		[[
		patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-manpage-automake.patch"
		cd "$SRC"
		autoreconf -vfi
	]],
		{ SRC = src }
	)
end

function build()
	autotools.configure(src, { "--sysconfdir=/etc" })
	autotools.make(src)
end

function package()
	autotools.install(src, { "docdir=/usr/share/doc" })
	zlicense(src .. "/COPYING")
end

function test()
	-- The entity catalogs the DocBook DTDs use, the configuration file
	-- sgmlwhich reports, and install-catalog's manual page.
	sh.run([[
		test -f "$ROOT/usr/share/sgml/sgml-iso-entities-8879.1986/catalog"
		grep -q 'ISO 8879:1986//ENTITIES Added Latin 1' "$ROOT/usr/share/sgml/sgml-iso-entities-8879.1986/catalog"
		test -f "$ROOT/usr/share/sgml/xml-iso-entities-8879.1986/catalog"
		test -f "$ROOT/etc/sgml/sgml.conf"
		"$ROOT/usr/bin/sgmlwhich" | grep -qx '/etc/sgml/sgml.conf'
		ls "$ROOT"/usr/share/man/man8/install-catalog.8* >/dev/null
	]])
	return true
end
