local version = ZOI.VERSION or "1.19.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"fc8a65ccc2119a020bc76f356fe0f7adb553ead0c4d28b7c6de008045b025e5a1c57ac6f3acb095ce42e15a9283c6e943cb9a6415c9d9433971528b592eea4f7"
-- Upstream signs releases (subkey 516B622918D15C478AB1EA3A5339A2BE82E07DEC of
-- key F4F3B91474D1EB29889BD0EF7E8403D5D673C366, Tatsuhiro Tsujikawa, Arch's
-- validpgpkeys), but the subkey is only bound with a SHA-1 signature, which
-- Zoi's verifier rejects. The signature was checked with gpg when this hash
-- was recorded, and the hash matches Gentoo's Manifest; the pinned hash is
-- the trust anchor.

-- As Arch Linux builds it, with upstream's tests (the release tarball
-- bundles munit).

metadata({
	name = "libnghttp3",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "HTTP/3 library written in C",
	website = "https://github.com/ngtcp2/nghttp3",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The ngtcp2 project",
		website = "https://nghttp2.org/nghttp3/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnghttp3.so.9" },
		hints = { dnf = "libnghttp3", pacman = "libnghttp3" },
	},
	tags = { "c", "library", "http", "networking" },
	sources = {
		{
			url = "https://github.com/ngtcp2/nghttp3/releases/download/v" .. version .. "/nghttp3-" .. version .. ".tar.xz",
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
					"zoi:@core/make",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "nghttp3-" .. version

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (HTTP/3 framing, QPACK and stream state), as Arch
	-- Linux runs them; then the staged library reports its version.
	autotools.check(src)
	sh.run(
		[[
		test -f "$ROOT/usr/lib/pkgconfig/libnghttp3.pc"
		w="$(mktemp -d "$PWD/nghttp3-test.XXXXXX")"
		cd "$w"
		printf '#include <stdio.h>\n#include <nghttp3/nghttp3.h>\nint main(void) { puts(nghttp3_version(0)->version_str); return 0; }\n' > t.c
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lnghttp3
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = "$VER"
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
