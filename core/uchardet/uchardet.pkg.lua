local version = ZOI.VERSION or "0.0.8"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- freedesktop.org publishes unsigned release tarballs. The hash matches
-- Alpine Linux's APKBUILD and Arch Linux's PKGBUILD (sha512).
local sha512 =
	"4a5dcc9ff021352f3b252e103ff1475cec62c974294b264ee9243f024633c3ae44be8c7733608624066113e635f8b156ecb08c8ff87c736d04b07641eb166382"

-- As Arch Linux builds it (CMake, the shared library and the uchardet
-- program, no static library), with upstream's tests.

metadata({
	name = "uchardet",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Encoding detector library ported from Mozilla",
	website = "https://www.freedesktop.org/wiki/Software/uchardet/",
	git = "https://gitlab.freedesktop.org/uchardet/uchardet",
	license = "MPL-1.1 OR GPL-2.0-or-later OR LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jehan Pagès, BYVoid and the uchardet contributors",
		website = "https://gitlab.freedesktop.org/uchardet/uchardet",
	},
	bins = { "uchardet" },
	provides = { "libuchardet.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libuchardet.so.0" },
		hints = { dnf = "uchardet", pacman = "uchardet", apt = "libuchardet0" },
	},
	tags = { "c++", "library", "cli", "encoding", "text" },
	sources = {
		{
			url = "https://www.freedesktop.org/software/uchardet/releases/uchardet-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

local src = "uchardet-" .. version

function build()
	-- Arch Linux's options. Upstream's CMakeLists still declares an old
	-- minimum CMake version, which CMake 4 refuses without the policy
	-- minimum.
	cmake.configure(src, "build", {
		"-DBUILD_STATIC=OFF",
		"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (sample texts in many languages and encodings);
	-- then the staged program detects UTF-8 and ISO-8859-1 text, and its
	-- manual page and pkg-config file are there.
	cmake.test("build")
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		w="$(mktemp -d "$PWD/uchardet-test.XXXXXX")"
		printf 'Gr\303\274\303\237e aus K\303\266ln, sch\303\266ne Gr\303\274\303\237e\n' > "$w/utf8.txt"
		"$ROOT/usr/bin/uchardet" "$w/utf8.txt" | grep -qix 'utf-8'
		printf 'Gr\374\337e aus K\366ln, sch\366ne Gr\374\337e und \344hnliches\n' > "$w/latin1.txt"
		"$ROOT/usr/bin/uchardet" "$w/latin1.txt" | grep -qiE '^(iso-8859-1|windows-1252)$'
		rm -rf "$w"
		ls "$ROOT"/usr/share/man/man1/uchardet.1* >/dev/null
		test -f "$ROOT/usr/lib/pkgconfig/uchardet.pc"
	]])
	return true
end
