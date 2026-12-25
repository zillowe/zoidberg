local version = ZOI.VERSION or "1.5.5"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for VideoLAN's GitLab
-- archive of the tag. Upstream publishes no signature.
local sha512 =
	"1bd117c17b6cb0a40278d87c068e76bffef80baa196662b08711b9fa4b10b8ac37fecb2ba00c77cfac9c3d1d94eb3e942663f7bf0fa3e4168723e4d08d937152"

-- As Arch Linux builds it (Meson, the library and the dav1d tool), with
-- upstream's checkasm tests and the Doxygen HTML documentation (with
-- Graphviz's graphs; Arch's dav1d-doc). Not built: the test-data tests (a
-- separate repository of AV1 streams). core/ffmpeg links it
-- (--enable-libdav1d).

metadata({
	name = "dav1d",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "AV1 cross-platform decoder focused on speed and correctness",
	website = "https://code.videolan.org/videolan/dav1d",
	git = "https://code.videolan.org/videolan/dav1d.git",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "VideoLAN and the dav1d authors",
		website = "https://www.videolan.org/projects/dav1d.html",
	},
	-- main: libdav1d.so.7 and the dav1d tool
	-- dev: the headers, libdav1d.so and the pkg-config file
	-- docs: the API documentation
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "dav1d" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libdav1d.so" },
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
			libs = { "libdav1d.so.7" },
			hints = { dnf = "libdav1d", pacman = "dav1d", apt = "libdav1d7" },
		},
	},
	tags = { "c", "library", "cli", "video", "codec", "av1" },
	sources = {
		{
			url = "https://code.videolan.org/videolan/dav1d/-/archive/" .. version .. "/dav1d-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/nasm",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- the dav1d tool's --verify (MD5 and xxHash output)
					"zoi:@core/xxhash",
					"zoi:@main/graphviz",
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
					"zoi:@core/dav1d",
				},
			},
			docs = {},
		},
	},
})

local src = "dav1d-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Denable_docs=true",
			"-Dtestdata_tests=false",
		})
		meson.compile("build")
		-- As Arch Linux: the documentation is not built by default.
		sh.run([[ninja -C build doc/html]])
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/libdav1d.so.*", "usr/bin" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libdav1d.so", "usr/lib/pkgconfig" })
	elseif sub == "docs" then
		-- As Arch Linux's dav1d-doc.
		sh.run([[
			find "$ROOT" -mindepth 1 -maxdepth 1 -exec rm -r {} +
			install -d "$ROOT/usr/share/doc/dav1d"
			cp -r build/doc/html "$ROOT/usr/share/doc/dav1d/"
		]])
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's checkasm tests (every SIMD function against the C
		-- code), then the staged tool.
		main = [[
			meson test -C build --print-errorlogs --no-rebuild
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/dav1d" --version 2>&1 | grep -qF "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/dav1d/dav1d.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" dav1d
		]],
		docs = [[
			test -s "$ROOT/usr/share/doc/dav1d/html/index.html"
			# Graphviz's graphs (and their legend).
			find "$ROOT/usr/share/doc/dav1d/html" -name '*__incl.*' -o -name 'graph_legend*' | grep -q .
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
