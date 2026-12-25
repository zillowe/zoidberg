local version = ZOI.VERSION or "1.4.2.12"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag in roc-streaming's fork (the original
-- upstream is dead, so Arch Linux and Fedora use the fork); the hash
-- matches Arch Linux's sha512sums and Fedora's sources file. Upstream signs
-- nothing.
local sha512 =
	"8228dffe7be5ef687d1d38775eae077fd0f7011099580b9cdfc0963704ee7b1332f73e911f244d20876578a394773d2eaa51d54f5851905d7c99ba0c117da295"

-- OpenFEC, forward erasure correction codecs (Reed-Solomon, LDPC
-- staircase), as Arch Linux builds it: shared, with upstream's tests.
-- main/roc-toolkit's FEC uses it.
--   main: libopenfec.so.1
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "openfec",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Open Forward Erasure Codecs",
	website = "https://github.com/roc-streaming/openfec",
	git = "https://github.com/roc-streaming/openfec",
	license = "CECILL-2.0 AND CECILL-C",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "INRIA and the Roc Streaming project",
		website = "https://github.com/roc-streaming/openfec",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libopenfec.so" },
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
			libs = { "libopenfec.so.1" },
			hints = { dnf = "openfec", pacman = "openfec" },
		},
	},
	tags = { "c", "library", "network", "fec" },
	sources = {
		{
			url = "https://github.com/roc-streaming/openfec/archive/v" .. version .. "/openfec-" .. version .. ".tar.gz",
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
					"zoi:@main/openfec",
				},
			},
		},
	},
})

local src = "openfec-" .. version
local dev_files = { "usr/include", "usr/lib/libopenfec.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-Wno-dev",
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

	zlicense(src .. "/LICENCE_CeCILL-C_V1-en.txt")
	zlicense(src .. "/Licence_CeCILL_V2-en.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- library's soname and API.
		main = [[
			ctest --test-dir build --output-on-failure
			readelf -d "$ROOT/usr/lib/libopenfec.so.1" | grep -q 'SONAME.*libopenfec.so.1'
			readelf -Ws --dyn-syms "$ROOT/usr/lib/libopenfec.so.1" | grep -q ' of_create_codec_instance$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/openfec/lib_common/of_openfec_api.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" openfec
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
