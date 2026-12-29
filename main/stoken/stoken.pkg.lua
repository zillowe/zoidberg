local version = ZOI.VERSION or "0.93"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.93 tag; the hash matches Alpine Linux's
-- APKBUILD and Fedora's sources file (sha512). Upstream signed its older
-- SourceForge tarballs only; Arch Linux builds the signed 0.92 tarball
-- with 0.93's nettle change (8fc6f0dd) as a patch.
local sha512 =
	"57e67786ec2a0c715e0bb256d359aae147beff72e1922452ed866859b551a6cc6bdce477f5b39c10ee00f5a2620f819660eb2eb706c4d0d3874c9871f29c5cb6"

-- stoken, the RSA SecurID-compatible software token (the stoken command,
-- libstoken and the GTK 3 stoken-gui), as Arch Linux builds it: nettle
-- and libxml2, with Arch's patch for nettle 4 (patches/). OpenConnect
-- (@main/openconnect) generates SecurID token codes with libstoken.
-- Upstream's tests run in test().
-- Split (Arch Linux ships one package, with GTK 3 optional):
--   main: stoken and libstoken
--   gui:  stoken-gui with its UI files, icon and desktop entries
--   dev:  the header, .so link and pkg-config file

metadata({
	name = "stoken",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "RSA SecurID-compatible software token for Linux/UNIX systems",
	long_description = [[
stoken makes the codes of RSA SecurID on this computer, instead of a hardware token.

- Imports tokens from files and links of RSA's own programs
- Shows the current code and how long it is valid
- Can protect the token with a password

It works with 128-bit (AES) tokens. `stoken` prints the codes on the command line.
]],
	screenshots = {
		{ url = "https://raw.githubusercontent.com/cernekee/stoken/v0.93/misc/screenshot-0.png", caption = "The current code and the next one" },
	},
	categories = { "system", "utilities" },
	website = "https://github.com/cernekee/stoken",
	git = "https://github.com/cernekee/stoken",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kevin Cernekee and the stoken contributors",
		website = "https://github.com/cernekee/stoken",
	},
	sub_packages = { "main", "gui", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "stoken" },
		gui = { "stoken-gui" },
		dev = {},
	},
	sub_provides = {
		main = { "libstoken.so" },
		gui = {},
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
			commands = { "stoken" },
			libs = { "libstoken.so.1" },
			hints = { dnf = "stoken-libs", pacman = "stoken", apt = "libstoken1" },
		},
		gui = {
			commands = { "stoken-gui" },
			hints = { dnf = "stoken-gui", pacman = "stoken", apt = "stoken" },
		},
	},
	tags = { "c", "securid", "otp", "token", "library", "cli" },
	sources = {
		{
			url = "https://github.com/cernekee/stoken/archive/v" .. version .. ".tar.gz",
			name = "stoken-" .. version .. ".tar.gz",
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
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/nettle",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/gnome/gtk3:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gmp",
					"zoi:@core/libxml2",
					"zoi:@core/nettle",
				},
			},
			gui = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/stoken",
				},
			},
			dev = {
				required = {
					"zoi:@main/stoken",
				},
			},
		},
	},
})

local src = "stoken-" .. version
local gui_files = {
	"usr/bin/stoken-gui",
	"usr/share/applications",
	"usr/share/man/man1/stoken-gui.1",
	"usr/share/pixmaps",
	"usr/share/stoken",
}
local dev_files = {
	"usr/include",
	"usr/lib/libstoken.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/0001-nettle-4.patch"
			autoreconf -fiv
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

	autotools.install(src)
	sh.run(
		[[
		install -Dm644 "$SRC/CHANGES" -t "$ROOT/usr/share/doc/stoken"
		rm -f "$ROOT"/usr/lib/*.la
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(gui_files)
		files.remove(dev_files)
	elseif sub == "gui" then
		files.keep(gui_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- program and library.
		main = [[
			make -C "$SRC" check
			out="$(LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/stoken" --version 2>&1 || true)"
			echo "$out" | grep -qF "$VER"
			readelf -d "$ROOT/usr/lib/libstoken.so.1" | grep -q 'libnettle'
			test ! -e "$ROOT/usr/bin/stoken-gui"
		]],
		gui = [[
			readelf -d "$ROOT/usr/bin/stoken-gui" | grep -q 'libgtk-3'
			ls "$ROOT"/usr/share/stoken/*.ui >/dev/null
			test -f "$ROOT/usr/share/applications/stoken-gui.desktop"
		]],
		dev = [[
			test -f "$ROOT/usr/include/stoken.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion stoken)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
