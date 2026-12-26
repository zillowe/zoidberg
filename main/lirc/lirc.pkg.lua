local version = ZOI.VERSION or "0.10.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (SourceForge); the hash matches Fedora's sources
-- file (sha512). Upstream signs nothing (Arch Linux pins the .tar.bz2 by
-- sha256). files/ holds Arch Linux's tmpfiles.d and logrotate files, whose
-- sha256s match the PKGBUILD.
local sha512 =
	"d4d2baf0c268162faa34947f8206df1fd1907fab29a9b8f83dc8852e03f837cc8dcb679cff436aa3aec52479ec579a3357d25bf0e6a83ff769d8eb2c60a12629"

-- LIRC, Linux Infrared Remote Control, as Arch Linux builds it: lircd,
-- lircmd and the irexec/irsend/irw/irrecord/mode2 tools with the input
-- device and uinput support (Arch's --enable-devinput --enable-uinput),
-- the user-space drivers (ALSA, USB through libusb-compat, X11 tools),
-- the Python modules and tools (lirc-setup, irdb-get, pronto2lirc), the
-- systemd units, tmpfiles.d and logrotate files, and the HTML manual.
-- Left off: the FTDI receiver driver, which needs libftdi (not packaged).
-- VLC's infrared control (@main/vlc:plugin-lirc) needs only the client
-- library, so it is split out.
-- Split into main (daemons, tools, drivers, Python modules, units and
-- configuration), libs (liblirc_client and liblirc, which the daemons
-- and clients load), dev (headers, .so links and pkg-config files) and
-- docs (the HTML manual).

metadata({
	name = "lirc",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Linux Infrared Remote Control utilities",
	website = "https://www.lirc.org/",
	git = "https://sourceforge.net/p/lirc/git/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christoph Bartelmus, Alec Leamas and the LIRC contributors",
		website = "https://www.lirc.org/",
	},
	sub_packages = { "main", "libs", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "irexec", "irrecord", "irsend", "irw", "lircd", "lircmd", "mode2", "lirc-setup", "irdb-get" },
		libs = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = {},
		libs = { "liblirc_client.so", "liblirc.so", "liblirc_driver.so" },
		dev = {},
		docs = {},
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
			hints = { dnf = "lirc", pacman = "lirc", apt = "lirc" },
		},
		libs = {
			libs = { "liblirc_client.so.0" },
			hints = { dnf = "lirc-libs", pacman = "lirc", apt = "liblirc-client0" },
		},
	},
	tags = { "infrared", "remote-control", "daemon", "cli" },
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/lirc/lirc-" .. version .. ".tar.gz",
				"https://src.fedoraproject.org/repo/pkgs/rpms/lirc/lirc-" .. version .. ".tar.gz/sha512/"
					.. sha512
					.. "/lirc-"
					.. version
					.. ".tar.gz",
			},
			sha512 = sha512,
		},
		{ path = "files/lirc.tmpfiles" },
		{ path = "files/lirc.logrotate" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/gcc",
					"zoi:@core/help2man",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/pyyaml",
					"zoi:@core/python/setuptools",
					"zoi:@core/systemd",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/libusb-compat:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/glibc",
					"zoi:@core/xorg/libx11",
					"zoi:@main/libusb-compat",
					"zoi:@main/lirc:libs",
				},
				optional = {
					"zoi:@core/python:lirc-setup, irdb-get and pronto2lirc",
					"zoi:@core/python/pyyaml:lirc-setup and irdb-get",
					"zoi:@main/python/pygobject:lirc-setup and irdb-get",
				},
			},
			libs = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/lirc:libs",
				},
			},
			docs = {},
		},
	},
})

service({
	units = {
		systemd = { "lircd.service" },
	},
})

local src = "lirc-" .. version
local libs_files = {
	"usr/lib/liblirc.so.*",
	"usr/lib/liblirc_client.so.*",
	"usr/lib/liblirc_driver.so.*",
}
local dev_files = {
	"usr/include",
	"usr/lib/liblirc.so",
	"usr/lib/liblirc_client.so",
	"usr/lib/liblirc_driver.so",
	"usr/lib/pkgconfig",
}
local doc_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		-- Without Doxygen's API documentation this line has no directory to
		-- enter, and links over doc/index.html in the sources instead.
		sh.run([[sed -i '/api-docs; ln -sf html\/index.html \.$/d' "$SRC/doc/Makefile.in"]], { SRC = src })
		autotools.configure(src, {
			"--sbindir=/usr/bin",
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--enable-devinput",
			"--enable-uinput",
			"--disable-static",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[
		install -Dm644 "$PKGLUADIR/files/lirc.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/lirc.conf"
		install -Dm644 "$PKGLUADIR/files/lirc.logrotate" "$ROOT/etc/logrotate.d/lirc"
		rm -rf "$ROOT"/var/run "$ROOT"/run
		find "$ROOT/usr/lib" -name '*.la' -delete
	]])
	if sub == "main" then
		files.remove(libs_files)
		files.remove(dev_files)
		files.remove(doc_files)
	elseif sub == "libs" then
		files.keep(libs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(doc_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged daemon and tools report their version, the input device
		-- driver is there, and lircd parses its staged configuration.
		main = [[
			export LD_LIBRARY_PATH="$PWD/$SRC/lib/.libs"
			"$ROOT/usr/bin/lircd" --version | grep -q "$VER"
			"$ROOT/usr/bin/irsend" --version | grep -q "$VER"
			ls "$ROOT"/usr/lib/lirc/plugins/devinput.so "$ROOT"/usr/lib/lirc/plugins/default.so >/dev/null
			test -f "$ROOT/etc/lirc/lirc_options.conf"
			test -f "$ROOT/usr/lib/systemd/system/lircd.service"
		]],
		-- The staged client library exports the client API VLC calls, and
		-- loads.
		libs = [[
			l="$ROOT/usr/lib/liblirc_client.so.0"
			test -e "$l"
			for f in lirc_init lirc_deinit lirc_nextcode lirc_code2char lirc_readconfig; do
				readelf -Ws --dyn-syms "$l" | grep -q " $f$"
			done
			python3 -c 'import ctypes, sys; ctypes.CDLL(sys.argv[1]).lirc_init' "$l"
		]],
		dev = [[
			test -f "$ROOT/usr/include/lirc/lirc_client.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion lirc)" = "$VER"
		]],
		docs = [[test -s "$ROOT/usr/share/doc/lirc/lirc.org/html/index.html" || ls "$ROOT"/usr/share/doc/lirc/*/*.html >/dev/null]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
