local version = ZOI.VERSION or "0.31.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's tag archive; the hash matches Alpine Linux's APKBUILD (sha512).
-- Upstream does not sign releases.
local sha512 =
	"8dcf4f25b53e84a16afa506214f17c3d2d7b0cc78d9d289b469ad8d1e481c4b355263eca3fb1e2b595c30734bc2d617fd38e00d17a14dcfa9de8c71580916265"

-- cmark, the CommonMark reference implementation in C (NeoChat renders
-- messages with it), as Arch Linux builds it: the shared library only, with
-- upstream's tests (the spec and regression tests, which run Python).
--   main: the library and the cmark program
--   dev:  headers, the .so link, the pkg-config file and the CMake package

metadata({
	name = "cmark",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "CommonMark parsing and rendering library and program in C",
	website = "https://github.com/commonmark/cmark",
	git = "https://github.com/commonmark/cmark",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "John MacFarlane",
		website = "https://commonmark.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cmark" },
		dev = {},
	},
	sub_provides = {
		main = { "libcmark.so" },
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
			libs = { "libcmark.so.0.31.2" },
			hints = { dnf = "cmark-lib", pacman = "cmark", apt = "libcmark0.31.2" },
		},
	},
	tags = { "c", "library", "markdown", "commonmark" },
	sources = {
		{
			url = "https://github.com/commonmark/cmark/archive/"
				.. version
				.. "/cmark-"
				.. version
				.. ".tar.gz",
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
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/cmark",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "cmark-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/libcmark.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: no static library.
			"-DBUILD_SHARED_LIBS=ON",
			"-DBUILD_TESTING=ON",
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

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's spec and regression tests, then the staged program.
		main = [[
			ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libcmark.so.$VER"
			printf '# Hi *there*\n' | LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/cmark" \
				| grep -q '<h1>Hi <em>there</em></h1>'
			test -f "$ROOT/usr/share/man/man1/cmark.1"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/cmark.h"
			test -L "$ROOT/usr/lib/libcmark.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libcmark)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/cmark/cmark-config.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
