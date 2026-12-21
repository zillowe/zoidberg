local version = ZOI.VERSION or "1.1.3.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.1.3.0 tag; the hash matches Fedora's sources
-- file (sha512). Upstream signs nothing.
local sha512 =
	"6432f26835e67cd83a1f31b10ff4f5a47b289e1b8ad886f35ef500598fe34adc224e0c81b07edaf09a447973e5cc7479ac485e0326a1a76daba8265ba3f40704"

-- OpenAPV, the Academy Software Foundation's reference encoder and decoder
-- of APV (Advanced Professional Video, the intra-frame mezzanine codec of
-- Samsung's phones, RFC 9924), as Fedora builds it (Arch Linux does not
-- package it): the shared library with its SSE/AVX2 (or NEON) kernels
-- chosen at run time, and the command-line encoder and decoder linked to
-- it; no static library. Upstream's tests (encode and decode of its sample
-- sequences and conformance streams) run in test(). core/ffmpeg links it
-- (--enable-liboapv), as Fedora's ffmpeg does. Split:
--   main: liboapv.so.11, oapv_app_enc and oapv_app_dec
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "openapv",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Reference encoder and decoder of the APV (Advanced Professional Video) codec",
	website = "https://github.com/AcademySoftwareFoundation/openapv",
	git = "https://github.com/AcademySoftwareFoundation/openapv",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Samsung Electronics and the OpenAPV contributors",
		website = "https://github.com/AcademySoftwareFoundation/openapv",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "oapv_app_dec", "oapv_app_enc" },
		dev = {},
	},
	sub_provides = {
		main = { "liboapv.so" },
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
			libs = { "liboapv.so.11" },
			hints = { dnf = "openapv-libs" },
		},
	},
	tags = { "c", "library", "video", "codec", "apv" },
	sources = {
		{
			url = "https://github.com/AcademySoftwareFoundation/openapv/archive/v"
				.. version
				.. "/openapv-"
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
					"zoi:@core/openapv",
				},
			},
		},
	},
})

local src = "openapv-" .. version

function build()
	once.run("built", function()
		-- The kernels (SSE/AVX2 or NEON) follow CMAKE_SYSTEM_PROCESSOR.
		cmake.configure(src, "build", {
			"-DCMAKE_SKIP_INSTALL_RPATH=ON",
			"-DOAPV_BUILD_SHARED_LIB=ON",
			"-DOAPV_BUILD_STATIC_LIB=OFF",
			"-DOAPV_APP_STATIC_BUILD=OFF",
			"-DENABLE_TESTS=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.keep({ "usr/bin", "usr/lib/liboapv.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/liboapv.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests: the sample sequences encoded and decoded with
		-- their hashes checked, and the conformance streams decoded.
		cmake.test("build")
		sh.run([[test -e "$ROOT/usr/lib/liboapv.so.11"]])
	elseif sub == "dev" then
		sh.run([[
			test -f "$ROOT/usr/include/oapv/oapv.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" oapv
		]])
	end
	return true
end
