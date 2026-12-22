local version = ZOI.VERSION or "1.0.0.20260213"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Fedora's sources file (sha512). Upstream publishes a sha256sum file
-- next to it but signs nothing.
local sha512 =
	"895d7f325214ae2174eafed98d3de466d59dd26b58e3220670c804078b94b718ab4a634bf5daddb9f6a0b13ffb9a132460f65ef512fa0af5e08077f85d84227e"

-- Anthy Unicode, the Japanese kana-kanji conversion library: the
-- maintained fork of Anthy (whose last release, 9100h, is from 2009) that
-- works in UTF-8, with its dictionary built from the sources (Canna's
-- alt-cannadic), as Fedora builds it (Arch Linux still packages the old
-- Anthy). Fcitx 5's Anthy engine (@main/fcitx5-anthy) prefers it over
-- Anthy. The Emacs Lisp files install as sources: Emacs is not packaged,
-- so they are not byte-compiled (-Demacs=disabled). Upstream's tests
-- run in test() against the dictionary in the build tree, as Fedora's
-- %check runs them.
-- Split into main (the libraries, dictionary, configuration and tools)
-- and dev (headers, .so links and pkg-config file).

metadata({
	name = "anthy-unicode",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Japanese character set input library for Unicode",
	website = "https://github.com/fujiwarat/anthy-unicode/wiki",
	git = "https://github.com/fujiwarat/anthy-unicode",
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Takao Fujiwara, the Anthy Project and the Anthy Unicode contributors",
		website = "https://github.com/fujiwarat/anthy-unicode",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"anthy-agent-unicode",
			"anthy-dic-tool-unicode",
			"anthy-morphological-analyzer-unicode",
		},
		dev = {},
	},
	sub_provides = {
		main = { "libanthy-unicode.so", "libanthydic-unicode.so", "libanthyinput-unicode.so" },
		dev = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/anthy-unicode.conf" },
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
			libs = { "libanthy-unicode.so.0" },
			hints = { dnf = "anthy-unicode" },
		},
	},
	tags = { "c", "library", "input-method", "i18n", "japanese" },
	sources = {
		{
			url = "https://github.com/fujiwarat/anthy-unicode/releases/download/"
				.. version
				.. "/anthy-unicode-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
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
					"zoi:@main/anthy-unicode",
				},
			},
		},
	},
})

local src = "anthy-unicode-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libanthy-unicode.so",
	"usr/lib/libanthydic-unicode.so",
	"usr/lib/libanthyinput-unicode.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		-- meson.build stamps the version with the date of the build; use
		-- the release's date instead, so the build is reproducible and the
		-- pkg-config version is the release's.
		sh.run(
			[[
			sed -i "s/run_command('date', '+%Y%m%d',/run_command('echo', '${VER##*.}',/" "$SRC/meson.build"
			grep -q "run_command('echo', '${VER##*.}'," "$SRC/meson.build"
		]],
			{ SRC = src, VER = version }
		)
		meson.setup(src, "build", { "-Demacs=disabled" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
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
		-- Upstream's tests against the dictionary in the build tree, with
		-- the configuration Fedora's %check writes for them, then the
		-- staged dictionary, configuration and tools.
		main = [[
			sed -e "s|@datadir@|$PWD|" -e "s|@PACKAGE@|build/mkanthydic|" \
				"$SRC/anthy-unicode.conf.in" > anthy-test.conf
			(
				export CONFFILE="$PWD/anthy-test.conf" HOME="$PWD/anthy-home"
				mkdir -p "$HOME"
				cd build/test
				./anthy --all
				./checklib
			)
			test -s "$ROOT/usr/share/anthy-unicode/anthy.dic"
			grep -q '^DIC_FILE /usr/share/anthy-unicode/anthy.dic' "$ROOT/etc/anthy-unicode.conf"
			test -e "$ROOT/usr/lib/libanthy-unicode.so.0"
			test -x "$ROOT/usr/bin/anthy-dic-tool-unicode"
		]],
		dev = [[
			test -f "$ROOT/usr/include/anthy-unicode-1.0/anthy/anthy.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion anthy-unicode)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
