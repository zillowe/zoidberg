local version = ZOI.VERSION or "0.35"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha256sums (no SHA-512 of this release is published
-- by Arch, Alpine, Fedora or Gentoo). Upstream publishes no signature.
local sha256 = "11a5f5084488c480f3ff5a24d64d7147bb64272bf60a0ba51330a56c5b50cab9"

-- The IJS raster printer driver protocol library, as Arch Linux builds it
-- (autoreconf, shared only, with ijs-config and its manual page made with
-- docbook-utils, the example client and server, and the specification).
-- Ghostscript drives IJS printer drivers (such as HPLIP's) with it.
-- Split into main (libijs, the examples and the specification) and dev
-- (headers, .so link, pkg-config file and ijs-config).

metadata({
	name = "ijs",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library implementing a protocol for transmission of raster page images",
	website = "https://www.openprinting.org/download/ijs/",
	git = "https://github.com/ArtifexSoftware/ijs",
	license = "AGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Raph Levien and Artifex Software",
		website = "https://www.openprinting.org/download/ijs/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ijs_client_example", "ijs_server_example" },
		dev = { "ijs-config" },
	},
	sub_provides = {
		main = { "libijs-0.35.so" },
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
			libs = { "libijs-0.35.so" },
			hints = { dnf = "libijs", pacman = "ijs", apt = "libijs-0.35" },
		},
	},
	tags = { "c", "library", "printing" },
	sources = {
		{
			url = "https://www.openprinting.org/download/ijs/download/ijs-" .. version .. ".tar.bz2",
			sha256 = sha256,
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
					-- ijs-config's manual page (docbook2man).
					"zoi:@core/docbook-utils",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					-- ijs-config is a shell script.
					"zoi:@core/bash",
					"zoi:@main/ijs",
				},
			},
		},
	},
})

local src = "ijs-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libijs.so",
	"usr/lib/pkgconfig",
	"usr/bin/ijs-config",
	"usr/share/man/man1",
}

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -vfi]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--enable-shared", "--mandir=/usr/share/man" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	sh.run([[install -Dm644 "$SRC/ijs_spec.pdf" "$ROOT/usr/share/doc/ijs/ijs_spec.pdf"]], { SRC = src })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/README")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream has no test suite: the staged library and examples (the
		-- client asks for a server) and the specification.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libijs-$VER.so"
			readelf -d "$ROOT/usr/bin/ijs_client_example" | grep -q "libijs-$VER.so"
			"$ROOT/usr/bin/ijs_client_example" 2>&1 | grep -q 'Must specify valid server'
			test -s "$ROOT/usr/share/doc/ijs/ijs_spec.pdf"
		]],
		dev = [[
			test -f "$ROOT/usr/include/ijs/ijs.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion ijs)" = "$VER"
			sh "$ROOT/usr/bin/ijs-config" --version | grep -q "$VER"
			ls "$ROOT"/usr/share/man/man1/ijs-config.1* >/dev/null
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
