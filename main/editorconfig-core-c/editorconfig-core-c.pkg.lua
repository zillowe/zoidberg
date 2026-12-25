local version = ZOI.VERSION or "0.12.11"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Fedora's sources
-- file and Alpine Linux's APKBUILD (sha512). Arch Linux builds the same tag
-- from git. Upstream signs nothing.
local sha512 =
	"ce2fc2c0c6d87ad13ccf3b84e4bc3f56f4643d01d436b7854627eef20572ae8284c4f0153511a9b2a6cbf84fb4eaf8522a1da9575227c872bb97066241b1acc4"
-- Upstream's test suite, a git submodule the archive leaves out, at the
-- commit the tag points to; the hash is Alpine Linux's (sha512).
local tests_commit = "d91029bdf1e3e0307714afe0d2cde7ba6fd208ab"
local tests_sha512 =
	"530ac91b7dc5b433c59251edd5928c6f9c579c343b85f0dbd7dc71de6eb2e34328dbb398f0e68a416f4f22c9c7bfa13a792bcfe4c0469902e3a1fe2ba6c9841f"

-- The EditorConfig C library and command-line tool, as Arch Linux builds
-- editorconfig-core-c: PCRE2 globbing, the man pages (Doxygen), and
-- upstream's test suite. GNOME Text Editor reads .editorconfig files with
-- it.
--   main: libeditorconfig, the editorconfig tool and its man pages
--   dev:  the header, .so link, static library, pkg-config and CMake files
--         (the CMake export names the static library, so it stays) and the
--         library's man page

metadata({
	name = "editorconfig-core-c",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "EditorConfig core code written in C (for use by plugins supporting EditorConfig parsing)",
	website = "https://editorconfig.org/",
	git = "https://github.com/editorconfig/editorconfig-core-c",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The EditorConfig Team",
		website = "https://editorconfig.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "editorconfig" },
		dev = {},
	},
	sub_provides = {
		main = { "libeditorconfig.so" },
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
			libs = { "libeditorconfig.so.0" },
			hints = { dnf = "editorconfig-libs", pacman = "editorconfig-core-c", apt = "libeditorconfig0" },
		},
	},
	tags = { "c", "library", "editor", "config" },
	sources = {
		{
			url = "https://github.com/editorconfig/editorconfig-core-c/archive/v"
				.. version
				.. "/editorconfig-core-c-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/editorconfig/editorconfig-core-test/archive/"
				.. tests_commit
				.. "/editorconfig-core-test-"
				.. tests_commit
				.. ".tar.gz",
			sha512 = tests_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/pcre2",
				},
			},
			dev = {
				required = {
					"zoi:@core/pcre2",
					"zoi:@main/editorconfig-core-c",
				},
			},
		},
	},
})

local src = "editorconfig-core-c-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libeditorconfig.so",
	"usr/lib/libeditorconfig_static.a",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
	"usr/share/man/man3",
}

function prepare()
	once.run("prepared", function()
		-- The test suite goes where the submodule would be; -Werror off, as
		-- Arch Linux does.
		sh.run(
			[[
			rmdir "$SRC/tests"
			mv "editorconfig-core-test-$TESTS" "$SRC/tests"
			sed -i 's|-Werror||' "$SRC/src/CMakeLists.txt"
		]],
			{ SRC = src, TESTS = tests_commit }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_DOCUMENTATION=ON" })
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

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (the editorconfig tool against the test suite's
		-- .editorconfig files), then the staged tool.
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			test -e "$ROOT/usr/lib/libeditorconfig.so.0"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/editorconfig" --version | grep -q "Version $VER"
			mkdir -p ec-test
			printf 'root = true\n[*.c]\nindent_style = tab\n' > ec-test/.editorconfig
			"$ROOT/usr/bin/editorconfig" "$PWD/ec-test/x.c" | grep -q '^indent_style=tab$'
			test -f "$ROOT/usr/share/man/man1/editorconfig.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/editorconfig/editorconfig.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion editorconfig)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/EditorConfig/EditorConfigConfig.cmake"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
