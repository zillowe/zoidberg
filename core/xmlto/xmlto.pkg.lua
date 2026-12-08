local version = ZOI.VERSION or "0.0.29"
-- xmlto releases are not signed. The hash matches Alpine Linux's APKBUILD
-- and Fedora's sources file. The release was published on Pagure, now
-- retired; Fedora's and Alpine's source caches still serve it.
local sha512 = "95b574262b00c5d6460d156a1be6b0684ed2683f4ee0140016f7c88d8cdd7a46b4e090a9e55cee44b7ce88efb68da9af27ff02a182481d05486ed44bea0cc2ce"

metadata({
	name = "xmlto",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Convert xml to many other formats",
	website = "https://codeberg.org/xmlto/xmlto",
	git = "https://codeberg.org/xmlto/xmlto",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The xmlto authors",
		website = "https://codeberg.org/xmlto/xmlto",
	},
	bins = { "xmlif", "xmlto" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xmlto" },
		hints = { dnf = "xmlto", pacman = "xmlto" },
	},
	tags = { "c", "cli", "xml", "documentation" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/curl",
					"zoi:@core/docbook-xsl",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/libxslt",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/libxslt",
			"zoi:@core/util-linux",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- The tarball has no generated configure script.
	cmd(
		[[
		for url in \
			"https://src.fedoraproject.org/repo/pkgs/xmlto/xmlto-$VER.tar.gz/sha512/$SHA512/xmlto-$VER.tar.gz" \
			"https://distfiles.alpinelinux.org/distfiles/v3.22/xmlto-$VER.tar.gz"; do
			curl -sSfL --retry 3 --retry-all-errors "$url" -o "xmlto-$VER.tar.gz" && break
		done
		echo "$SHA512  xmlto-$VER.tar.gz" | sha512sum -c -
		tar -xf "xmlto-$VER.tar.gz"
		cd "xmlto-$VER"
		autoreconf -fi
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "xmlto-$VER"
		./configure BASH=/bin/bash --prefix=/usr --mandir=/usr/share/man
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "xmlto-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)
	zlicense("xmlto-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -x "$ROOT/usr/bin/xmlto"
		test -f "$ROOT/usr/share/man/man1/xmlto.1"
	]],
		opts
	)
	return true
end
