local version = ZOI.VERSION or "2.3.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Gentoo's Manifest. It was
-- also upstream's release tarball until upstream replaced that one on
-- 2026-12-20, only to fill 3rdparty/utfcpp (which is removed here). Arch
-- Linux builds the git tag. Upstream publishes no signature.
local sha512 =
	"800fe379d22d863111a22257a57d81b8e561722e8baf41dc06719913276c31f80f29dda8afd1b99f02c277d9f22e813c54c3329564bbf0ea3448c0bc6575862a"

-- As Arch Linux builds it (shared libtag and libtag_c), against the system
-- utfcpp headers (@main/utfcpp; the copy the release carries is removed),
-- with upstream's CppUnit tests (@main/cppunit), as Arch Linux runs them.
-- main has the libraries; dev the headers, .so links, pkg-config and CMake
-- files and taglib-config.

metadata({
	name = "taglib",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library for reading and editing the metadata of audio formats",
	website = "https://taglib.org/",
	git = "https://github.com/taglib/taglib",
	license = "LGPL-2.1-only OR MPL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Scott Wheeler and the TagLib developers",
		website = "https://taglib.org/",
	},
	-- main: libtag.so.2 and libtag_c.so.2
	-- dev: the headers, .so links, pkg-config and CMake files, taglib-config
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = { "taglib-config" },
	},
	sub_provides = {
		main = { "libtag.so", "libtag_c.so" },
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
			libs = { "libtag.so.2" },
			hints = { dnf = "taglib", pacman = "taglib", apt = "libtag2" },
		},
	},
	tags = {
		"c++",
		"library",
		"audio",
		"metadata",
	},
	sources = {
		{
			url = {
				"https://github.com/taglib/taglib/archive/v" .. version .. "/taglib-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/a9/taglib-" .. version .. ".tar.gz",
			},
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
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					-- upstream's tests
					"zoi:@main/cppunit:dev",
					"zoi:@main/utfcpp",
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
					"zoi:@core/glibc",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@core/bash",
					"zoi:@main/taglib",
				},
			},
		},
	},
})

local src = "taglib-" .. version
local dev_files = {
	"usr/bin/taglib-config",
	"usr/include",
	"usr/lib/libtag.so",
	"usr/lib/libtag_c.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function prepare()
	-- The system utfcpp only.
	once.run("prepared", function()
		sh.run([[rm -rf "$SRC/3rdparty/utfcpp"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DBUILD_TESTING=ON",
			"-DBUILD_EXAMPLES=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING.LGPL")
	zlicense(src .. "/COPYING.MPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then the C binding sets
		-- and reads back the title of a generated WAV file.
		main = [[
			ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libtag.so.2"
			test -e "$ROOT/usr/lib/libtag_c.so.2"
			python3 - <<'EOF'
import wave
with wave.open("t.wav", "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(8000)
    w.writeframes(b"\0\0" * 8000)
EOF
			cat > t.c <<'EOF'
#include <string.h>
#include <tag_c.h>
int main(void) {
	TagLib_File *f = taglib_file_new("t.wav");
	if (!f || !taglib_file_is_valid(f)) return 1;
	taglib_tag_set_title(taglib_file_tag(f), "Zoi test");
	if (!taglib_file_save(f)) return 2;
	taglib_file_free(f);
	f = taglib_file_new("t.wav");
	return strcmp(taglib_tag_title(taglib_file_tag(f)), "Zoi test") == 0 ? 0 : 3;
}
EOF
			cc t.c -o t -I"$SRC/bindings/c" -L"$ROOT/usr/lib" -Wl,-rpath-link,"$ROOT/usr/lib" \
				-l:libtag_c.so.2
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.wav t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/taglib/tag.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion taglib)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
