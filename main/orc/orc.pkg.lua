local version = ZOI.VERSION or "0.4.44"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest, and the
-- release is also checked against its signature. Arch Linux builds the
-- signed git tag.
local sha512 =
	"8325073add0ab0a6df392a0ffe5b65675084b3ad6728ddd40c54e7d95318d970db691b3949890a81f183e7b4aadeadb0a68471d2c30e2da1f3d684e8c1592935"
-- Tim-Philipp Müller, who signs GStreamer releases (listed by Arch Linux).
local signing_keys = {
	"D637032E45B8C6585B9456565D2EEE6F6F349D7C",
}
local series = version:match("^(%d+%.%d+)")

-- As Arch Linux builds it (every code generation target, the orc-test
-- library, orcc and orc-bugreport, upstream's tests, the hotdoc API
-- documentation, with hotdoc's C extension on libclang), without the
-- benchmarks and examples. main has the libraries and tools; dev the
-- headers, .so links and pkg-config files; docs the HTML documentation
-- (Arch's orc-docs).

metadata({
	name = "orc",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Optimized Inner Loop Runtime Compiler, for SIMD code in GStreamer and others",
	website = "https://gstreamer.freedesktop.org/modules/orc.html",
	git = "https://gitlab.freedesktop.org/gstreamer/orc",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Schleef and the GStreamer developers",
		website = "https://gstreamer.freedesktop.org/",
	},
	-- main: liborc-0.4.so.0, liborc-test-0.4.so.0, orcc and orc-bugreport
	-- dev: the headers, .so links and pkg-config files
	-- docs: the hotdoc API documentation
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "orc-bugreport", "orcc" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "liborc-" .. series .. ".so", "liborc-test-" .. series .. ".so" },
		dev = {},
		docs = {},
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
			libs = { "liborc-" .. series .. ".so.0" },
			hints = { dnf = "orc", pacman = "orc", apt = "liborc-0.4-0t64" },
		},
	},
	tags = {
		"c",
		"library",
		"compiler",
		"simd",
		"gstreamer",
	},
	sources = {
		{
			url = "https://gstreamer.freedesktop.org/src/orc/orc-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					-- the API documentation: hotdoc's C extension parses
					-- the headers with libclang
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/llvm:clang-libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/python/hotdoc",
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
					"zoi:@main/orc",
				},
			},
			docs = {},
		},
	},
})

local src = "orc-" .. version
local dev_files = { "usr/include", "usr/lib/liborc-*.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dbenchmarks=disabled",
			"-Dexamples=disabled",
			"-Dhotdoc=enabled",
			"-Dorc-test=enabled",
			"-Dtests=enabled",
			"-Dtools=enabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then orcc compiling
		-- a small program.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/liborc-$SERIES.so.0"
			printf '.function add\n.dest 2 d int16_t\n.source 2 s1 int16_t\n.source 2 s2 int16_t\naddw d, s1, s2\n' > t.orc
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/orcc" --implementation -o t.c t.orc
			grep -q 'add' t.c
			rm t.orc t.c
		]],
		dev = [[
			test -f "$ROOT/usr/include/orc-$SERIES/orc/orc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion orc-$SERIES)" = "$VER"
		]],
		docs = [[
			find "$ROOT/usr/share/doc" -name index.html -print -quit | grep -q .
			grep -rlq 'orc_program_new' "$ROOT/usr/share/doc"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version, SERIES = series })
	end
	return true
end
