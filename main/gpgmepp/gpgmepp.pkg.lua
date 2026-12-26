local version = ZOI.VERSION or "2.2.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GnuPG's release tarball; the hash matches Fedora's sources file
-- (SHA512), and the release is checked against its signature. Arch Linux
-- builds the same release from its git tag.
local sha512 =
	"e69f7298ad4b10e476d8b450ee383c072dcff9a5b8bb893842ce79d8997115e93083c0215781be7b11a1dcd592d667890d1a6f6b6207e37fea9bc611de81c1fe"
-- The GnuPG release signing keys (gnupg.org/signature_key.asc, which
-- Fedora checks this release with); Arch Linux lists the first two for
-- gpgme.
local signing_keys = {
	"6DAA6E64A76D2840571B4902528897B826403ADA", -- Werner Koch (dist signing 2020)
	"AC8E115BF73E2D8D47FA9908E98E9B2D19C6C8BD", -- Niibe Yutaka (GnuPG Release Key)
	"3B761AE4E63BF3519CE7D63BECB664CBE1332EEF", -- Alexander Kulbartsch (GnuPG Release Key)
	"D02AE49173BDAD56E4F88223707E56D3DEF4115C", -- Ingo Klöcker (Release Signing Key 2026)
	"02F38DFF731FF97CB039A1DA549E695E905BA208", -- GnuPG.com (Release Signing Key 2021)
	"1493269DE61F124AA69A316E3ADF34EBDBB200A4", -- GnuPG.com (Release Signing Key 2026)
}

-- The C++ bindings of GPGME, split out of gpgme 2 into their own project,
-- as Arch Linux builds them (shared, without the tests, which need a
-- GnuPG home with test keys). KWallet's GPG wallets use them, and KDE PIM
-- (Kleopatra, KMail) will.
--   main: libgpgmepp
--   dev:  the headers, .so link, pkg-config file and CMake package

metadata({
	name = "gpgmepp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C++ bindings for GPGME",
	website = "https://gnupg.org/software/gpgme/index.html",
	git = "https://github.com/gpg/gpgmepp",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GnuPG Project",
		website = "https://www.gnupg.org",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libgpgmepp.so" },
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
			libs = { "libgpgmepp.so.7" },
			hints = { dnf = "gpgmepp", pacman = "gpgmepp" },
		},
	},
	tags = { "c++", "library", "gnupg", "crypto" },
	sources = {
		{
			url = "https://gnupg.org/ftp/gcrypt/gpgmepp/gpgmepp-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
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
					"zoi:@core/gpgme",
					"zoi:@core/libgpg-error",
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
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/gpgme",
					"zoi:@core/libgpg-error",
				},
			},
			dev = {
				required = {
					"zoi:@core/gpgme",
					"zoi:@core/libgpg-error",
					"zoi:@main/gpgmepp",
				},
			},
		},
	},
})

local src = "gpgmepp-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libgpgmepp.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		-- Outside of git, upstream calls every version "-unknown", also in
		-- the pkg-config file and the CMake package.
		sh.run(
			[[
			f="$SRC/cmake/modules/G10GetFullVersion.cmake"
			grep -qF 'set(version "${version}-unknown")' "$f"
			sed -i 's/set(version "${version}-unknown")/set(version "${version}")/' "$f"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=OFF" })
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

	zlicense(src .. "/COPYING.LIB")
	zlicense(src .. "/COPYING.LESSER")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libgpgmepp.so.7"
			readelf -d "$ROOT/usr/lib/libgpgmepp.so.7" | grep -q 'libgpgme\.so'
		]],
		-- A program built against the staged headers and the library of the
		-- build tree (main has the staged one) initialises GPGME.
		dev = [[
			test -f "$ROOT/usr/include/gpgme++/context.h"
			test -f "$ROOT/usr/lib/cmake/Gpgmepp/GpgmeppConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gpgmepp)" = "$VER"
			rm -rf gpgmepp-test && mkdir -p gpgmepp-test
			cat > gpgmepp-test/t.cpp <<'EOF'
#include <gpgme++/global.h>
#include <gpgme++/error.h>
int main()
{
	GpgME::initializeLibrary();
	GpgME::Error e;
	return e.code() == 0 ? 0 : 1;
}
EOF
			g++ gpgmepp-test/t.cpp -o gpgmepp-test/t -I"$ROOT/usr/include" -Lbuild/src -lgpgmepp -lgpgme
			LD_LIBRARY_PATH="$PWD/build/src" ./gpgmepp-test/t
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
