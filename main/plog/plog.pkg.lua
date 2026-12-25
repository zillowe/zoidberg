local version = ZOI.VERSION or "1.1.11"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Upstream publishes no tarball of its own and signs
-- nothing.
local sha512 =
	"b51b83a2b478a54d83333590a4f157e3fdeea08903486249d537811afef370ce9968197efb534f2b4084a5a7a7253e5e2d7e191d602451ea625d645a39f195dc"

-- plog, the header-only C++ logging library, as Alpine Linux and Fedora
-- package it: the headers in /usr/include/plog and its CMake package
-- (plog::plog). Arch Linux has no plog package (its libdatachannel builds
-- the bundled git submodule); @main/libdatachannel builds against this one
-- instead of its bundled copy. Upstream's samples are not built (they are
-- examples, not tests). test() logs through the staged headers.

metadata({
	name = "plog",
	repo = "main",
	version = version,
	revision = "1",
	description = "Portable, simple and extensible C++ logging library",
	website = "https://github.com/SergiusTheBest/plog",
	git = "https://github.com/SergiusTheBest/plog",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sergey Podobry",
		website = "https://github.com/SergiusTheBest",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/include/plog/Log.h" },
		hints = { dnf = "plog-devel", apt = "libplog-dev" },
	},
	tags = { "c++", "library", "header-only", "logging" },
	sources = {
		{
			url = "https://github.com/SergiusTheBest/plog/archive/refs/tags/" .. version .. ".tar.gz",
			name = "plog-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/gcc",
		},
	},
})

local src = "plog-" .. version

function build()
	cmake.configure(src, "build", {
		"-DPLOG_BUILD_SAMPLES=OFF",
		"-DPLOG_BUILD_TESTS=OFF",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- A program logs a line through the staged headers to a file, and the
	-- CMake package is in place.
	sh.run([=[
		test -f "$ROOT/usr/lib/cmake/plog/plogConfig.cmake"
		test -f "$ROOT/usr/lib/cmake/plog/plogConfigVersion.cmake"
		w="$(mktemp -d "$PWD/plog-test.XXXXXX")"
		cat > "$w/t.cc" <<'EOF'
#include <plog/Log.h>
#include <plog/Initializers/RollingFileInitializer.h>
int main(int, char **argv) {
	plog::init(plog::info, argv[1]);
	PLOGI << "zoi plog test";
	return 0;
}
EOF
		g++ -std=c++17 -I"$ROOT/usr/include" -o "$w/t" "$w/t.cc"
		"$w/t" "$w/log.txt"
		grep -q 'zoi plog test' "$w/log.txt"
		rm -rf "$w"
	]=])
	return true
end
