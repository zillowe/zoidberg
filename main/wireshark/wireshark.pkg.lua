local version = ZOI.VERSION or "5.0.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, pinned by hash: the sha512 is Gentoo's
-- Manifest's and Alpine Linux's APKBUILD's, the sha256 the one in upstream's
-- signed SIGNATURES-5.0.1.txt; both are checked.
local sha512 =
	"d167c74240515ae836516d4bf1aa6d8bc90ab7c451f2ab0097c25ea91372a5fe238d1196a5997f874ba1965368b4f6d583c506eccf33f0cd1cfd596ca660c60d"
local sha256 = "5be0b0432a0d9db9a178d71ac3f58b7fc6b53471bfcbdd18be93d4caf79aa251"

-- Wireshark, the network protocol analyzer, as Arch Linux builds it:
--   main: the Qt program
--   cli:  tshark, dumpcap, editcap and the other commands, the libraries,
--         plugins and capture helpers (SSH, Android, udpdump, ...)
--   dev:  headers and build files for plugins
--
-- Only dumpcap captures: it alone gets rights (cap_net_raw and
-- cap_net_admin, no setuid), and only root and members of the group
-- wireshark may run it; everything that parses packets runs as the user.
-- Nobody is put in that group: its members can read all traffic of the
-- computer. As Fedora, USB capture needs the group usbmon (files/), and the
-- refusal names the group (patches/). Left off: Stratoshark and falco's
-- plugins (libsinsp is not packaged), names of SNMP objects (libsmi, as Arch
-- Linux) and the check for updates, which is Zoi's.

metadata({
	name = "wireshark",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Network traffic and protocol analyzer",
	website = "https://www.wireshark.org/",
	git = "https://gitlab.com/wireshark/wireshark",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Gerald Combs and the Wireshark contributors",
		website = "https://www.wireshark.org/",
	},
	sub_packages = { "main", "cli", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "wireshark" },
		cli = {
			"capinfos",
			"captype",
			"dumpcap",
			"editcap",
			"mergecap",
			"randpkt",
			"rawshark",
			"reordercap",
			"sharkd",
			"text2pcap",
			"tshark",
		},
		dev = {},
	},
	sub_provides = {
		main = {},
		cli = { "libwireshark.so", "libwiretap.so", "libwsutil.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			commands = { "wireshark" },
			hints = { dnf = "wireshark", pacman = "wireshark-qt", apt = "wireshark" },
		},
		cli = {
			commands = { "tshark", "dumpcap" },
			hints = { dnf = "wireshark-cli", pacman = "wireshark-cli", apt = "tshark" },
		},
	},
	tags = { "c", "networking", "security", "gui", "cli", "qt" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
	},
	sources = {
		{
			url = {
				"https://www.wireshark.org/download/src/all-versions/wireshark-" .. version .. ".tar.xz",
				"https://1.eu.dl.wireshark.org/src/wireshark-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoctor",
					"zoi:@core/brotli:dev",
					"zoi:@core/c-ares",
					"zoi:@core/cmake",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/gnutls",
					"zoi:@core/ilbc:dev",
					"zoi:@core/krb5",
					"zoi:@core/libcap",
					"zoi:@core/libgcrypt",
					"zoi:@core/libmaxminddb",
					"zoi:@core/libnghttp2",
					"zoi:@core/libnghttp3",
					"zoi:@core/libnl",
					"zoi:@core/libpcap",
					"zoi:@core/libssh",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/lz4",
					"zoi:@core/ninja",
					"zoi:@core/opencore-amr:dev",
					"zoi:@core/opus:dev",
					"zoi:@core/patch",
					"zoi:@core/pcre2",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- upstream's tests
					"zoi:@core/python/pytest",
					"zoi:@core/python/pytest-xdist",
					-- unshare, for the tests of the cli sub-package.
					"zoi:@core/util-linux",
					"zoi:@core/snappy:dev",
					"zoi:@core/speexdsp:dev",
					"zoi:@core/systemd",
					"zoi:@core/xxhash",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/bcg729",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/multimedia:dev",
					"zoi:@main/kde/qt6/svg:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/lua54",
					"zoi:@main/minizip-ng:dev",
					"zoi:@main/sbc:dev",
					"zoi:@main/spandsp:dev",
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
					"zoi:@core/speexdsp",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/multimedia",
					"zoi:@main/kde/qt6/svg",
					"zoi:@main/minizip-ng",
					"zoi:@main/shared-mime-info",
					"zoi:@main/wireshark:cli",
					"zoi:@main/xdg-utils",
				},
			},
			cli = {
				required = {
					"zoi:@core/brotli:libs",
					"zoi:@core/c-ares",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/ilbc",
					"zoi:@core/krb5",
					"zoi:@core/libcap",
					"zoi:@core/libgcrypt",
					"zoi:@core/libmaxminddb",
					"zoi:@core/libnghttp2",
					"zoi:@core/libnghttp3",
					"zoi:@core/libnl",
					"zoi:@core/libpcap",
					"zoi:@core/libssh",
					"zoi:@core/libxml2",
					"zoi:@core/lz4",
					"zoi:@core/opencore-amr",
					"zoi:@core/opus",
					"zoi:@core/pcre2",
					"zoi:@core/snappy",
					"zoi:@core/speexdsp",
					"zoi:@core/systemd:libs",
					"zoi:@core/xxhash",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/bcg729",
					"zoi:@main/lua54",
					"zoi:@main/sbc",
					"zoi:@main/spandsp",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/wireshark:cli",
				},
			},
		},
	},
})

local src = "wireshark-" .. version

-- The files upstream installs, by sub-package; cli has the rest.
local parts = {
	main = {
		"usr/bin/wireshark",
		"usr/share/applications",
		"usr/share/icons",
		"usr/share/man/man1/wireshark.1",
		"usr/share/metainfo",
		"usr/share/mime",
	},
	dev = {
		"usr/include",
		"usr/lib/cmake",
		"usr/lib/libwireshark.so",
		"usr/lib/libwiretap.so",
		"usr/lib/libwsutil.so",
		"usr/lib/pkgconfig",
	},
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-name-the-group.patch"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run([[
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_BUILD_TYPE=None \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_INSTALL_LIBEXECDIR=lib \
				-DCMAKE_SKIP_INSTALL_RPATH=TRUE \
				-DBUILD_stratoshark=OFF \
				-DENABLE_LUA=ON \
				-DENABLE_SINSP=OFF \
				-DENABLE_SMI=OFF \
				-DENABLE_SOFTWARE_UPDATE=OFF \
				-DENABLE_ZLIBNG=OFF \
				-DVCSVERSION_OVERRIDE="v$VER, Zoidberg" \
				-Wno-dev
			cmake --build build -j"$(nproc)"
			# Found by CMake, or silently left out.
			grep -q '^#define HAVE_LUA 1' build/config.h
			grep -q '^#define HAVE_LIBPCAP 1' build/config.h
			grep -q '^#define HAVE_LIBGNUTLS 1' build/config.h
		]], { SRC = src, VER = version })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	sh.run([[
		DESTDIR="$ROOT" cmake --install build
		DESTDIR="$ROOT" cmake --install build --component Development
	]])
	if sub == "cli" then
		files.remove(parts.main)
		files.remove(parts.dev)
		sh.run([[
			f="$PKGLUADIR/files"
			install -Dm644 "$f/wireshark.sysusers" "$ROOT/usr/lib/sysusers.d/wireshark.conf"
			install -Dm644 "$f/90-wireshark-usbmon.rules" "$ROOT/usr/lib/udev/rules.d/90-wireshark-usbmon.rules"
			chmod 750 "$ROOT/usr/bin/dumpcap"
		]])
		zchown("${usrroot}/usr/bin/dumpcap", "root", "wireshark")
		zsetcap("${usrroot}/usr/bin/dumpcap", "cap_net_admin,cap_net_raw=ep")
	else
		files.keep(parts[sub])
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			export LD_LIBRARY_PATH="$PWD/build/run"
			QT_QPA_PLATFORM=offscreen "$ROOT/usr/bin/wireshark" --version | grep -qF "Wireshark $VER"
			test -f "$ROOT/usr/share/applications/org.wireshark.Wireshark.desktop"
		]],
		-- Upstream's tests, without those that capture (no network
		-- interface to use) or need a display or the journal; then the
		-- staged tshark reads a capture made by the staged randpkt. Started
		-- by root, as builds are, Wireshark runs no Lua scripts and ignores
		-- the tests' directories: they run as another user where the kernel
		-- lets one be made, and without those that need that elsewhere.
		cli = [[
			cmake --build build --target test-programs -j"$(nproc)"
			run="$PWD/build/run"
			# nobody: test_unit_wsutil looks its own user up.
			user="unshare --map-user=65534 --map-group=65534"
			skip="not sdjournal"
			getent passwd 65534 || skip="$skip and not test_unit_wsutil"
			if ! $user true; then
				echo "No user namespaces: the tests that root cannot pass do not run." >&2
				user=
				skip="$skip and not wslua and not ProfileInherit and not NameResolutionInherit"
				skip="$skip and not DissectProtobuf and not DumpGlossaries and not TsharkExtcap"
			fi
			(
				cd "$SRC"
				$user python3 -m pytest --program-path "$run" --disable-capture --disable-gui \
					--skip-missing-programs=stratoshark,strato,falcodump,sshdig \
					-k "$skip"
			)
			test "$(stat -c %a "$ROOT/usr/bin/dumpcap")" = 750
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			# Without Lua, the list of features has the name but no version.
			"$ROOT/usr/bin/tshark" --version | grep 'Lua [0-9]'
			"$ROOT/usr/bin/randpkt" -c 5 -t dns "$PWD/zoi.pcapng"
			test "$("$ROOT/usr/bin/tshark" -r "$PWD/zoi.pcapng" | wc -l)" = 5
		]],
		dev = [[
			test -f "$ROOT/usr/include/wireshark/epan/packet.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion wireshark)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
