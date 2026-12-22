local version = ZOI.VERSION or "2.6"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- rtmpdump has no release tarballs: this is GitHub's archive of the v2.6
-- commit in upstream's mirror, as Gentoo fetches it; the hash matches
-- Gentoo's Manifest (SHA512). Arch Linux builds the same tag from
-- git.ffmpeg.org. Upstream signs nothing.
local commit = "6f6bb1353fc84f4cc37138baa99f586750028a01"
local sha512 =
	"e6c108576fdd3430d81e2f72b343864eee5d6be396c9378a2ae2bfc871e9464e20d7bd057a47ef2449a301d933b29265e7ffd3383631b24fc035f5483337bbce"

-- rtmpdump and librtmp, the RTMP streaming client library, as Arch Linux
-- builds them: GnuTLS (with Nettle) for the crypto instead of OpenSSL,
-- Arch's patch for Nettle 4 (patches/), the shared library only.
-- gst-plugins-bad's rtmpsrc and rtmpsink use it.
--   main: librtmp.so.1 and rtmpdump, rtmpgw, rtmpsrv, rtmpsuck
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "rtmpdump",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A toolkit for RTMP streams",
	website = "https://rtmpdump.mplayerhq.hu/",
	git = "https://git.ffmpeg.org/rtmpdump",
	license = "GPL-2.0-only AND LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andrej Stepanchuk, Howard Chu and the rtmpdump contributors",
		website = "https://rtmpdump.mplayerhq.hu/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "rtmpdump", "rtmpgw", "rtmpsrv", "rtmpsuck" },
		dev = {},
	},
	sub_provides = {
		main = { "librtmp.so" },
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
			libs = { "librtmp.so.1" },
			hints = { dnf = "librtmp", pacman = "rtmpdump", apt = "librtmp1" },
		},
	},
	tags = { "c", "library", "network", "streaming", "rtmp" },
	sources = {
		{
			url = "https://github.com/mirror/rtmpdump/archive/" .. commit .. ".tar.gz",
			name = "rtmpdump-" .. version .. ".tar.gz",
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
					"zoi:@core/gnutls",
					"zoi:@core/make",
					"zoi:@core/nettle",
					"zoi:@core/patch",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/nettle",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@core/gnutls",
					"zoi:@core/zlib",
					"zoi:@main/rtmpdump",
				},
			},
		},
	},
})

local src = "rtmpdump-" .. commit
local dev_files = { "usr/include", "usr/lib/librtmp.so", "usr/lib/pkgconfig" }
local make_args = [[prefix=/usr sbindir=/usr/bin mandir=/usr/share/man libdir=/usr/lib]]

function prepare()
	once.run("prepared", function()
		sh.run([[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/nettle-4.patch"
			cd "$SRC"
			sed -e 's/^CRYPTO=OPENSSL/#CRYPTO=OPENSSL/' -e 's/#CRYPTO=GNUTLS/CRYPTO=GNUTLS/' -i Makefile librtmp/Makefile
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC" OPT="${CFLAGS:-}" XLDFLAGS="${LDFLAGS:-}" ]] .. make_args, { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[make -C "$SRC" DESTDIR="$ROOT" ]] .. make_args .. [[ install]], { SRC = src })
	sh.run([[rm -f "$ROOT"/usr/lib/librtmp.a]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/librtmp/COPYING", "COPYING.librtmp")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- No upstream tests: the staged library uses GnuTLS, and the
		-- staged rtmpdump starts and parses its options.
		main = [[
			readelf -d "$ROOT/usr/lib/librtmp.so.1" | grep -q 'NEEDED.*libgnutls'
			! readelf -d "$ROOT/usr/lib/librtmp.so.1" | grep -q 'NEEDED.*libssl'
			out="$(LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/rtmpdump" --help 2>&1 || true)"
			printf '%s\n' "$out" | grep -q 'RTMPDump'
		]],
		dev = [[
			test -f "$ROOT/usr/include/librtmp/rtmp.h"
			grep -q '^Version: v\?2' "$ROOT/usr/lib/pkgconfig/librtmp.pc"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
