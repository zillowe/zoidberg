local version = ZOI.VERSION or "3.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Arch Linux's PKGBUILD. Upstream signs the tarball with
-- signify (liblzf-<version>.tar.gz.sig), which Zoi cannot verify, so the
-- pinned hash is the trust anchor.
local sha512 =
	"701f70245a11e7cf3412b14ed26bf7b1464512d5b0cf3f913e70ebfdfe20574b8ebbae5a78f4b56ac0034d54830380309cac3057ca00a8028edbde3d091141f5"

-- A very small LZF data compression library, as Arch Linux builds liblzf:
-- upstream ships only a plain Makefile building a static library, so
-- Fedora's autoconf patch (which Arch Linux applies) builds liblzf.so, its
-- pkg-config file and the lzf tool, after regenerating the build system
-- (bootstrap.sh). @extra/virtualbox links it instead of its own copy.

metadata({
	name = "liblzf",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A very small data compression library",
	website = "https://software.schmorp.de/pkg/liblzf.html",
	license = "BSD-2-Clause OR GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Marc Alexander Lehmann",
		website = "https://software.schmorp.de/",
	},
	-- main: liblzf.so.1 and the lzf/unlzf tool
	-- dev: lzf.h, lzfP.h, liblzf.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	bins = { "lzf", "unlzf" },
	sub_bins = {
		main = { "lzf", "unlzf" },
		dev = {},
	},
	sub_provides = {
		main = { "liblzf.so" },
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
			libs = { "liblzf.so.1" },
			hints = { dnf = "liblzf", pacman = "liblzf", apt = "liblzf1" },
		},
	},
	tags = {
		"c",
		"library",
		"compression",
	},
	sources = {
		{
			url = "https://dist.schmorp.de/liblzf/liblzf-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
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
					"zoi:@main/liblzf",
				},
			},
		},
	},
})

local src = "liblzf-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-autoconf.patch"
			cd "$SRC"
			sh ./bootstrap.sh
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives. As Arch Linux, unlzf is lzf under another name (it
	-- decompresses when called so).
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		sh.run([[ln -s lzf "$ROOT/usr/bin/unlzf"]])
		files.keep({ "usr/bin/*", "usr/lib/liblzf.so.*" })
		zdoc(src .. "/Changes")
		zdoc(src .. "/README")
	elseif sub == "dev" then
		files.remove({ "usr/bin", "usr/lib/liblzf.so.*" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged tool (linked against the staged library) compresses
		-- data that lzf and unlzf both decompress back to the same bytes.
		main = [[
			test -e "$ROOT/usr/lib/liblzf.so.1"
			readelf -d "$ROOT/usr/bin/lzf" | grep -q 'liblzf\.so\.1'
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			w="$(mktemp -d "$PWD/lzf-test.XXXXXX")"
			seq 1 20000 > "$w/orig"
			"$ROOT/usr/bin/lzf" -c < "$w/orig" > "$w/data.lzf"
			test "$(stat -c %s "$w/data.lzf")" -lt "$(stat -c %s "$w/orig")"
			"$ROOT/usr/bin/lzf" -d < "$w/data.lzf" > "$w/back"
			cmp "$w/back" "$w/orig"
			"$ROOT/usr/bin/unlzf" < "$w/data.lzf" > "$w/back2"
			cmp "$w/back2" "$w/orig"
			rm -rf "$w"
		]],
		-- The pkg-config version is the patch's (3.6.0 for 3.6).
		dev = [[
			test -f "$ROOT/usr/include/lzf.h"
			test -L "$ROOT/usr/lib/liblzf.so"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" liblzf
			case "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion liblzf)" in
				"$VER" | "$VER".*) ;;
				*) exit 1 ;;
			esac
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
