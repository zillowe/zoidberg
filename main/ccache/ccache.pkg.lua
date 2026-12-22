local version = ZOI.VERSION or "4.14.4"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- Upstream's release tarball, pinned by the sha512 Fedora's `sources`
-- publishes for it, and checked against its Minisign signature with the
-- key published on https://ccache.dev/download.html (Arch Linux checks the
-- signed git tag instead).
local sha512 =
	"4ae9fadaa6459d7ff2183953f15280270d632cb36531d5dddd75914d10a125e83c8b17da1bdf45442d0e7a86f891c29265d941df84fb1e66e43ee27c9f8d547a"

-- ccache, built as Arch Linux builds it: with CMake, linked to the system
-- BLAKE3, fmt, hiredis (the Redis storage backend), xxHash and zstd, the
-- HTTP storage backend, its manual (man page and HTML, from AsciiDoc) and
-- the masquerade directory /usr/lib/ccache/bin (links named after the
-- compilers, for putting first in PATH). tl-expected, cpp-httplib and
-- cxxurl are the copies upstream bundles: Zoidberg does not package them.
-- Upstream's unit and integration tests (unit tests with the system
-- doctest) run in test(), as Arch's check().

metadata({
	name = "ccache",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Compiler cache that speeds up recompilation by caching previous compilations",
	website = "https://ccache.dev/",
	git = "https://github.com/ccache/ccache",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Joel Rosdahl and the ccache contributors",
		website = "https://ccache.dev/",
	},
	bins = { "ccache" },
	scope = "system",
	-- The masquerade links and the private libraries (hiredis, BLAKE3) make
	-- it a system package.
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "ccache" },
		hints = { dnf = "ccache", pacman = "ccache", apt = "ccache" },
	},
	tags = { "cpp", "cli", "compiler", "cache", "development" },
	sources = {
		{
			url = "https://github.com/ccache/ccache/releases/download/v"
				.. version
				.. "/ccache-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
			sig = ".minisig",
			keys = { "minisign:RWQX7yXbBedVfI4PNx6FLdFXu9GHUFsr28s4BVGxm4BeybtnX3P06saF" },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoctor",
					"zoi:@core/cmake",
					"zoi:@core/fmt",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/xxhash",
					"zoi:@core/zstd",
					"zoi:@main/doctest",
					"zoi:@main/hiredis:dev",
					"zoi:@main/libblake3:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fmt",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/xxhash",
			"zoi:@core/zstd",
			"zoi:@main/hiredis",
			"zoi:@main/libblake3",
		},
	},
})

local src = "ccache-" .. version

function build()
	-- DEPS=LOCAL: what is missing fails the configuration instead of being
	-- downloaded.
	cmake.configure(src, "build", {
		"-DDEPS=LOCAL",
		"-DREDIS_STORAGE_BACKEND=ON",
		"-DHTTP_STORAGE_BACKEND=ON",
		"-DENABLE_DOCUMENTATION=ON",
		"-DENABLE_TESTING=ON",
		"-Wno-dev",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	-- The masquerade directory, as Arch Linux's (with relative links), for
	-- the compilers by their plain and their target-prefixed names.
	sh.run(
		[[
		d="$ROOT/usr/lib/ccache/bin"
		install -dm755 "$d"
		host="$(gcc -dumpmachine)"
		for prog in gcc g++ c++; do
			ln -sf ../../../bin/ccache "$d/$prog"
			ln -sf ../../../bin/ccache "$d/$host-$prog"
		done
		for prog in cc clang clang++; do
			ln -sf ../../../bin/ccache "$d/$prog"
		done
		install -Dm644 -t "$ROOT/usr/share/doc/ccache" "$SRC"/doc/*.md "$SRC"/doc/*.adoc
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE.adoc")
	zlicense(src .. "/GPL-3.0.txt")
end

function test()
	-- Upstream's unit and integration tests (Arch Linux's check()), then the
	-- staged ccache: the second identical compilation is a cache hit, and
	-- the masquerade link runs ccache.
	cmake.test("build")
	sh.run([=[
		export CCACHE_DIR="$(mktemp -d "$PWD/ccache-dir.XXXXXX")"
		C="$ROOT/usr/bin/ccache"
		"$C" --version | grep -qF "ccache version $VER"
		"$C" --version | grep -q 'redis'
		test -s "$ROOT/usr/share/man/man1/ccache.1"
		test "$(readlink -f "$ROOT/usr/lib/ccache/bin/gcc")" = "$(readlink -f "$C")"
		w="$(mktemp -d "$PWD/ccache-test.XXXXXX")"
		printf 'int zoi(void) { return 42; }\n' > "$w/a.c"
		"$C" gcc -c "$w/a.c" -o "$w/a.o"
		"$C" gcc -c "$w/a.c" -o "$w/b.o"
		"$C" --print-stats | grep -Eq '^(direct_cache_hit|preprocessed_cache_hit)[[:space:]]+[1-9]'
		cmp "$w/a.o" "$w/b.o"
		rm -rf "$w" "$CCACHE_DIR"
	]=], { VER = version })
	return true
end
