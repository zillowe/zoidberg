local version = ZOI.VERSION or "2.8.23"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Fedora's sources file and Gentoo's Manifest (sha512). Upstream signs nothing (Arch Linux
-- builds the git tag).
local sha512 =
	"ddfc320c7140731eaf7cf1b0a89cc160fc874a83c8a094c0001b2087eb389aa6182a751c31dca723f354a4da489380f24737c5eb4cf29ca72801177a2c0e8f0e"

-- Enchant, the spell checking wrapper (fcitx5's word prediction,
-- @main/fcitx5, and GTK applications' spell checking), as Arch Linux
-- builds it (relocatable, no static library), with the Hunspell
-- (@main/hunspell), Nuspell (@main/nuspell), Aspell (@main/aspell), Hspell
-- (@main/hspell, Hebrew) and Voikko (@main/libvoikko, Finnish) providers. Arch Linux builds every
-- provider into enchant with their libraries as optional dependencies;
-- here each provider is its own sub-package, Hunspell's installed by
-- default:
--   main:     libenchant-2, enchant-2 and enchant-lsmod-2, the manual pages
--   dev:      headers, .so link and pkg-config file
--   hunspell: the Hunspell provider (dictionaries in /usr/share/hunspell)
--   nuspell:  the Nuspell provider
--   aspell:   the Aspell provider
--   hspell:   the Hspell provider (Hebrew)
--   voikko:   the Voikko provider (Finnish, with @main/voikko-fi)
-- Upstream's tests need UnitTest++, which is not packaged; test() checks
-- the staged programs and providers.

metadata({
	name = "enchant",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A wrapper library for generic spell checking",
	website = "https://rrthomas.github.io/enchant/",
	git = "https://github.com/rrthomas/enchant",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dom Lachowicz, Reuben Thomas and the Enchant contributors",
		website = "https://rrthomas.github.io/enchant/",
	},
	sub_packages = { "main", "dev", "hunspell", "nuspell", "aspell", "hspell", "voikko" },
	main_subs = { "main", "hunspell" },
	sub_bins = {
		main = { "enchant-2", "enchant-lsmod-2" },
		dev = {},
		hunspell = {},
		nuspell = {},
		aspell = {},
		hspell = {},
		voikko = {},
	},
	sub_provides = {
		main = { "libenchant-2.so" },
		dev = {},
		hunspell = {},
		nuspell = {},
		aspell = {},
		hspell = {},
		voikko = {},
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
			libs = { "libenchant-2.so.2" },
			commands = { "enchant-2" },
			hints = { dnf = "enchant2", pacman = "enchant", apt = "libenchant-2-2" },
		},
	},
	tags = { "c", "library", "spell-checker", "i18n" },
	sources = {
		{
			url = "https://github.com/rrthomas/enchant/releases/download/v" .. version .. "/enchant-" .. version .. ".tar.gz",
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:dev",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/aspell:dev",
					"zoi:@main/hspell:dev",
					"zoi:@main/hunspell:dev",
					"zoi:@main/libvoikko:dev",
					"zoi:@main/nuspell:dev",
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
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:dev",
					"zoi:@main/enchant",
				},
			},
			hunspell = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/enchant",
					"zoi:@main/hunspell",
				},
			},
			nuspell = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/enchant",
					"zoi:@main/nuspell",
				},
			},
			aspell = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/aspell",
					"zoi:@main/enchant",
				},
			},
			hspell = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/enchant",
					"zoi:@main/hspell",
				},
			},
			voikko = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/enchant",
					"zoi:@main/libvoikko",
				},
				optional = {
					"zoi:@main/voikko-fi: the Finnish dictionary",
				},
			},
		},
	},
})

local src = "enchant-" .. version
local providers = {
	hunspell = { "usr/lib/enchant-2/enchant_hunspell.so" },
	nuspell = { "usr/lib/enchant-2/enchant_nuspell.so" },
	aspell = { "usr/lib/enchant-2/enchant_aspell.so" },
	hspell = { "usr/lib/enchant-2/enchant_hspell.so" },
	voikko = { "usr/lib/enchant-2/enchant_voikko.so" },
}
local dev_files = {
	"usr/include",
	"usr/lib/libenchant-2.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--enable-relocatable",
			"--with-hunspell",
			"--with-nuspell",
			"--with-hspell",
			"--with-voikko",
			"--with-aspell",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if providers[sub] then
		files.keep(providers[sub])
	else
		for _, paths in pairs(providers) do
			files.remove(paths)
		end
		if sub == "main" then
			files.remove(dev_files)
		elseif sub == "dev" then
			files.keep(dev_files)
		end
	end

	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/enchant-2" -v | grep -F "$VER"
			test -x "$ROOT/usr/bin/enchant-lsmod-2"
			test -e "$ROOT/usr/lib/libenchant-2.so.2"
			ls "$ROOT"/usr/share/man/man1/enchant-2.1* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/enchant-2/enchant.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion enchant-2)" = "$VER"
		]],
		hunspell = [[readelf -d "$ROOT/usr/lib/enchant-2/enchant_hunspell.so" | grep -q 'libhunspell']],
		nuspell = [[readelf -d "$ROOT/usr/lib/enchant-2/enchant_nuspell.so" | grep -q 'libnuspell']],
		aspell = [[readelf -d "$ROOT/usr/lib/enchant-2/enchant_aspell.so" | grep -q 'libaspell']],
		hspell = [[readelf -d "$ROOT/usr/lib/enchant-2/enchant_hspell.so" | grep -q 'libhspell']],
		voikko = [[readelf -d "$ROOT/usr/lib/enchant-2/enchant_voikko.so" | grep -q 'libvoikko']],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
