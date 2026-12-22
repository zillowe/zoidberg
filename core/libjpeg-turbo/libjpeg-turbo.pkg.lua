local version = ZOI.VERSION or "3.2.2"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"81eee19e9a4a6464750ed741be8fc5290582b52f51f67fa5bdf2b8b913e456218e62fcb661b3fed56c56a68a8aecc6bb936cdbd4c7ea2aa74607670f0b7d034d"
-- The libjpeg-turbo Project's signing key (listed by Arch Linux); the
-- committed key is keys.openpgp.org's copy, whose bindings are current.
local signing_keys = {
	"0338C8D8D9FDA62CF9C421BD7EC2DBB6F4DBF434",
}

-- As Arch Linux builds it: libjpeg with the libjpeg 8 API and ABI
-- (libjpeg.so.8), libturbojpeg, the cjpeg/djpeg/jpegtran tools, and
-- jpegint.h, which some programs include. The SIMD extensions are written
-- in NASM assembly on amd64 (hence nasm there); on arm64 they are Neon
-- intrinsics built by the C compiler, so nasm is only needed on amd64.

local build_deps = {
	"zoi:@core/cmake",
	"zoi:@core/gcc",
	"zoi:@core/ninja",
	-- for the check in test()
	"zoi:@core/pkgconf",
}
if SYSTEM.ARCH == "amd64" then
	table.insert(build_deps, "zoi:@core/nasm")
end

metadata({
	name = "libjpeg-turbo",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "JPEG image codec with accelerated baseline compression and decompression",
	website = "https://libjpeg-turbo.org/",
	git = "https://github.com/libjpeg-turbo/libjpeg-turbo",
	license = "BSD-3-Clause AND IJG",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "D. R. Commander and the libjpeg-turbo contributors",
		website = "https://libjpeg-turbo.org/",
	},
	bins = { "cjpeg", "djpeg", "jpegtran", "rdjpgcom", "wrjpgcom", "tjbench" },
	provides = { "libjpeg.so", "libturbojpeg.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libjpeg.so.8", "libturbojpeg.so.0" },
		hints = { dnf = "libjpeg-turbo", pacman = "libjpeg-turbo" },
	},
	tags = { "c", "library", "image", "jpeg" },
	sources = {
		{
			url = "https://github.com/libjpeg-turbo/libjpeg-turbo/releases/download/"
				.. version
				.. "/libjpeg-turbo-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = build_deps,
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "libjpeg-turbo-" .. version

function build()
	cmake.configure(src, "build", { "-DENABLE_STATIC=OFF", "-DWITH_JPEG8=ON", "-Wno-dev" })
	cmake.build("build")
end

function package()
	cmake.install("build")
	sh.run([[install -Dm644 "$SRC/src/jpegint.h" "$ROOT/usr/include/jpegint.h"]], { SRC = src })
	zlicense(src .. "/LICENSE.md")
	zlicense(src .. "/README.ijg")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then a round trip through
	-- the staged tools.
	sh.run(
		[[
		ctest --test-dir build --output-on-failure --stop-on-failure -j"$(nproc)"
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		test -e "$ROOT/usr/lib/libjpeg.so.8"
		test -e "$ROOT/usr/lib/libturbojpeg.so.0"
		test -f "$ROOT/usr/include/jpegint.h"
		w="$(mktemp -d "$PWD/jpeg-test.XXXXXX")"
		"$ROOT/usr/bin/cjpeg" -quality 90 "$SRC/testimages/testorig.ppm" > "$w/t.jpg"
		"$ROOT/usr/bin/djpeg" -ppm "$w/t.jpg" > "$w/t.ppm"
		head -c 2 "$w/t.ppm" | grep -q P6
		"$ROOT/usr/bin/jpegtran" -rotate 90 "$w/t.jpg" > "$w/r.jpg"
		test -s "$w/r.jpg"
		rm -rf "$w"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libjpeg libturbojpeg
	]],
		{ SRC = src }
	)
	return true
end
