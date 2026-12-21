local version = ZOI.VERSION or "4.3.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Arch Linux's PKGBUILD,
-- Gentoo's Manifest and Fedora's sources file (SHA512). Upstream signs it
-- with Harri Pitkänen's key, which Arch Linux lists, but that key's user
-- IDs are bound with SHA-1 signatures, which Zoi does not accept: the hash
-- stands in.
local sha512 =
	"8b6a8d52a43414c5acbc4582dbee4ba4687c204fdf59f097b202f80138bbe079d1feedcc9e13819078b7366de9a629d81c491e782435b64634e5ff38701038f5"

-- Voikko, the Finnish spell checker, hyphenator and grammar checker
-- library, as Arch Linux builds it: without HFST (Arch has it off; the
-- Finnish dictionary, @main/voikko-fi, is in Voikko's own VFST format),
-- dictionaries looked up in /usr/share/voikko, and the ctypes Python
-- module installed into site-packages, as Arch Linux installs it.
-- Enchant (@main/enchant) and Sonnet (@main/kde/sonnet) load it. Split:
--   main: the library, the voikkospell/voikkohyphenate/voikkogc tools, the
--         voikkovfstc dictionary compiler, the Python module and manual
--         pages
--   dev:  the headers, the .so link and the pkg-config file

metadata({
	name = "libvoikko",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A spelling and grammar checker, hyphenator and collection of related linguistic data for Finnish language",
	website = "https://voikko.puimula.org/",
	git = "https://github.com/voikko/corevoikko",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Harri Pitkänen and the Voikko project",
		website = "https://voikko.puimula.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "voikkospell", "voikkohyphenate", "voikkogc", "voikkovfstc" },
		dev = {},
	},
	sub_provides = {
		main = { "libvoikko.so" },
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
			libs = { "libvoikko.so.1" },
			commands = { "voikkospell" },
			hints = { dnf = "libvoikko", pacman = "libvoikko", apt = "libvoikko1" },
		},
	},
	tags = { "c++", "library", "spell-checker", "finnish", "i18n" },
	sources = {
		{
			url = "https://www.puimula.org/voikko-sources/libvoikko/libvoikko-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/glibc:locales",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
				optional = {
					"zoi:@core/python: the libvoikko Python module",
					"zoi:@main/voikko-fi: the Finnish dictionary",
				},
			},
			dev = {
				required = {
					"zoi:@main/libvoikko",
				},
			},
		},
	},
})

local src = "libvoikko-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libvoikko.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		-- As Arch Linux: a UTF-8 locale, which the build's Python scripts
		-- need for the Finnish text they generate.
		sh.run(
			[[
			cd "$SRC"
			./configure --prefix=/usr --disable-static --enable-hfst=false \
				--with-dictionary-path=/usr/share/voikko
			sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
			make -j"$(nproc)"
		]],
			{ SRC = src, LANG = "en_US.UTF-8" }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	-- As Arch Linux: the ctypes module, into site-packages.
	sh.run(
		[[
		sp="$ROOT$(python -c "import sysconfig; print(sysconfig.get_path('purelib'))")"
		install -Dm644 "$SRC/python/libvoikko.py" "$sp/libvoikko.py"
	]],
		{ SRC = src }
	)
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
		-- The staged library loads through the staged Python module and
		-- lists the dictionaries of an empty dictionary path.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libvoikko.so.1"
			readelf -d "$ROOT/usr/bin/voikkospell" | grep -q 'libvoikko\.so\.1'
			test -x "$ROOT/usr/bin/voikkovfstc"
			mkdir -p empty-dicts
			sp="$(python -c "import sysconfig; print(sysconfig.get_path('purelib'))")"
			PYTHONPATH="$ROOT$sp" python -c '
import libvoikko
assert libvoikko.Voikko.listDicts("empty-dicts") == []
'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libvoikko/voikko.h"
			test -L "$ROOT/usr/lib/libvoikko.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libvoikko)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
