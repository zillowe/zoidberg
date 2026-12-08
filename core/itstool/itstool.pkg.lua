local version = ZOI.VERSION or "2.0.7"
-- The release tarball is not signed (Arch Linux builds from the signed git
-- tag instead). The hash matches Gentoo's Manifest.
local sha512 = "710c188e518a7eccbf9d31df59692fd6acc79430589a93ef4333f33f74440c311c340614ca74cc43191830567a98024d0981325ccd83a8fd9b75410d9dd91992"

metadata({
	name = "itstool",
	repo = "core",
	version = version,
	revision = "2",
	description = "XML to PO and back again",
	website = "https://itstool.org/",
	git = "https://github.com/itstool/itstool",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Shaun McCance",
		website = "https://itstool.org/",
	},
	bins = { "itstool" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "itstool" },
		hints = { dnf = "itstool", pacman = "itstool" },
	},
	tags = { "python", "cli", "i18n", "xml" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/libxml2",
					-- configure checks for libxml2's Python module.
					"zoi:@core/libxml2:python",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/docbook-xml",
			"zoi:@core/libxml2:python",
			"zoi:@core/python",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- Arch Linux's upstream fixes: a crash, regular expression quoting, and
	-- untranslated nodes. They change itstool.in, which configure turns
	-- into the itstool script.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.itstool.org/itstool/itstool-$VER.tar.bz2" \
			-o "itstool-$VER.tar.bz2"
		echo "$SHA512  itstool-$VER.tar.bz2" | sha512sum -c -
		tar -xf "itstool-$VER.tar.bz2"
		cd "itstool-$VER"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "itstool-$VER"
		./configure --prefix=/usr
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "itstool-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)
	zlicense("itstool-" .. version .. "/COPYING")
	zlicense("itstool-" .. version .. "/COPYING.GPL3")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/itstool" --version | grep -F "$VER"
	]],
		opts
	)
	return true
end
