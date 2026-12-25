local version = ZOI.VERSION or "3.2.16"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitLab's tag archive; the hash matches Fedora's sources file (SHA512).
-- Arch Linux lists a signing key (Matrix.org olm,
-- 56CF24AEE5F4513280CC594BF75FDC22C1DE8453) but checks no signature for
-- the archive, which GitLab generates; that key has also expired.
local sha512 =
	"504ddc91297e7aef99e9b25f73b33bac29716ca33eb333bf1217b719d8862438e2cdaadd88cef3dc84e9f618bcc9eeeaf7e513f2d6909cc4a3d98a5dd79b0581"

-- libolm, the reference implementation of Matrix's Olm and Megolm
-- end-to-end encryption ratchets (libQuotient, and so NeoChat, use it), as
-- Arch Linux builds its libolm pkgbase, with upstream's tests. Upstream
-- has deprecated libolm in favour of vodozemac and no longer maintains it;
-- libQuotient 0.9 still needs it.
--   main:   the library
--   dev:    headers, the .so link, the pkg-config file and the CMake package
--   python: the Python bindings (Arch Linux's python-olm)

metadata({
	name = "libolm",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Implementation of the Olm and Megolm cryptographic ratchets",
	website = "https://gitlab.matrix.org/matrix-org/olm",
	git = "https://gitlab.matrix.org/matrix-org/olm",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Matrix.org Foundation",
		website = "https://matrix.org/",
	},
	sub_packages = { "main", "dev", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		python = {},
	},
	sub_provides = {
		main = { "libolm.so" },
		dev = {},
		python = {},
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
			libs = { "libolm.so.3" },
			hints = { dnf = "libolm", pacman = "libolm", apt = "libolm3" },
		},
		python = {
			hints = { dnf = "python3-olm", pacman = "python-olm", apt = "python3-olm" },
		},
	},
	tags = { "c++", "library", "matrix", "cryptography", "e2ee" },
	sources = {
		{
			url = "https://gitlab.matrix.org/matrix-org/olm/-/archive/"
				.. version
				.. "/olm-"
				.. version
				.. ".tar.bz2",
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
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cffi",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libolm",
				},
			},
			python = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/cffi",
					"zoi:@main/libolm",
				},
			},
		},
	},
})

local src = "olm-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/libolm.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: upstream's CMakeLists predates CMake 3.5.
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
		})
		cmake.build("build")
		-- The bindings build against the library in build/ (found through
		-- ../build from python/, as Arch Linux links it).
		sh.run([[ln -sfn ../build "$SRC/build"]], { SRC = src })
		python.build(src .. "/python")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "python" then
		python.install(src .. "/python")
	else
		cmake.install("build")
		if sub == "main" then
			files.remove(dev_files)
		elseif sub == "dev" then
			files.keep(dev_files)
		end
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's C++ tests, then the staged library's version.
		main = [[
			ctest --test-dir build/tests --output-on-failure
			test -e "$ROOT/usr/lib/libolm.so.3"
			nm -D "$ROOT/usr/lib/libolm.so.3" | grep -q ' T olm_create_account'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/olm/olm.h"
			test -L "$ROOT/usr/lib/libolm.so"
			test -f "$ROOT/usr/lib/cmake/Olm/OlmConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion olm)" = "$VER"
		]],
		-- The staged bindings create an account against the build tree's
		-- library.
		python = [=[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			LD_LIBRARY_PATH="$PWD/build" PYTHONPATH="$site" python3 -c '
import olm
a = olm.Account()
assert a.identity_keys["curve25519"]
'
		]=],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
