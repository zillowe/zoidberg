local version = ZOI.VERSION or "2.3.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- GNU's release tarball, checked against its signature by Tim Ruehsen, the
-- maintainer. The sha512 matches Fedora's sources, Gentoo's Manifest and
-- Alpine Linux's APKBUILD.
local sha512 =
	"f2521eade2f20c5c9a9c4484f48b16039cd7bb4d8e9d75318181167c196aa60784b8a896a28b26c814f92dbfe46cf3f41b4dd49358c0c58d6f86fdc79449dd30"
local signing_key = "1CB27DBC98614B2D5841646D08302DB6A2670428"

-- The successor of wget: several downloads at once, HTTP/2 and compressed
-- pages, with its library, libwget. It is installed next to @core/wget and
-- stays `wget2`; unlike Fedora, wget is not replaced by it, as some options
-- (FTP, WARC files) are missing. With Fedora's patches (from upstream).
-- Left off: libhsts and lzip, whose libraries Zoidberg does not have.

metadata({
	name = "wget2",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fast file and website downloader, successor of wget",
	website = "https://gitlab.com/gnuwget/wget2",
	git = "https://gitlab.com/gnuwget/wget2",
	license = "GPL-3.0-or-later AND LGPL-3.0-or-later AND GFDL-1.3-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tim Ruehsen and the GNU Wget2 contributors",
		website = "https://gitlab.com/gnuwget/wget2",
	},
	bins = { "wget2" },
	provides = { "libwget.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "wget2" },
		hints = { dnf = "wget2", apt = "wget2" },
	},
	tags = { "c", "download", "http", "cli", "networking" },
	sources = {
		{
			url = {
				"https://ftp.gnu.org/gnu/wget/wget2-" .. version .. ".tar.gz",
				"https://ftpmirror.gnu.org/wget/wget2-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/brotli",
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gnutls",
					"zoi:@core/gpgme",
					"zoi:@core/libidn2",
					"zoi:@core/libnghttp2",
					"zoi:@core/libpsl",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/brotli",
			"zoi:@core/bzip2",
			"zoi:@core/ca-certificates",
			"zoi:@core/glibc",
			"zoi:@core/gnutls",
			"zoi:@core/gpgme",
			"zoi:@core/libidn2",
			"zoi:@core/libnghttp2",
			"zoi:@core/libpsl",
			"zoi:@core/pcre2",
			"zoi:@core/xz",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
	test = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "wget2-" .. version

function prepare()
	sh.run([[
		cd "$SRC"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done
	]], { SRC = src })
end

function build()
	-- The tarball has the manual pages, so nothing is made from the
	-- documentation.
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--disable-doc",
		"--disable-static",
		"--with-bzip2",
		"--with-gpgme",
		"--with-lzma",
		"--with-ssl=gnutls",
		"--without-libhsts",
		"--without-libmicrohttpd",
		"--without-lzip",
	})
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		rm -f "$ROOT/usr/bin/wget2_noinstall"
		find "$ROOT/usr/lib" -name '*.la' -delete
		install -Dm644 -t "$ROOT/usr/share/man/man1" "$SRC/docs/man/man1/wget2.1"
		install -Dm644 -t "$ROOT/usr/share/man/man3" "$SRC"/docs/man/man3/*.3
		test ! -e "$ROOT/usr/bin/wget"
	]], { SRC = src })
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSER")
end

function test()
	-- Upstream's unit tests; those of downloads need a server library with
	-- certificates of their own. The staged program then downloads from a
	-- server on localhost.
	sh.run([[
		make -C "$SRC/unit-tests" check || { cat "$SRC/unit-tests/test-suite.log"; exit 1; }
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		w="$ROOT/usr/bin/wget2"
		"$w" --version > wget2-version
		grep -qF "GNU Wget2 $VER" wget2-version
		for f in +brotlidec +bzip2 +gpgme +http2 +ipv6 +lzma +psl +zstd; do
			grep -qF -- "$f" wget2-version
		done
		readelf -d "$w" | grep -qF '[libwget.so.5]'
		d="$(mktemp -d "$PWD/wget2-test.XXXXXX")"
		echo needle > "$d/page"
		python3 -m http.server --bind 127.0.0.1 --directory "$d" 18083 > /dev/null 2>&1 &
		pid=$!
		ok=
		for i in $(seq 20); do
			if "$w" -q --no-config --tries=1 -O "$d/got" http://127.0.0.1:18083/page; then ok=1; break; fi
			sleep 1
		done
		kill "$pid"
		wait "$pid" || true
		test "$ok" = 1
		cmp "$d/page" "$d/got"
		rm -rf "$d"
	]], { SRC = src, VER = version })
	return true
end
