local version = ZOI.VERSION or "2.2.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GnuPG's release tarball; the hash matches Fedora's sources file
-- (SHA512), and the release is checked against its signature. Arch Linux
-- builds the same release from its git tag.
local sha512 =
	"cb3bf6f43d4bd9180bf0383b151819114e47dd73cf9b08be37de01d9722ac9abfd5ecb66fd6d4f9326102c7344f1dcf7d7c63fe0dd2551b41e7e38f0cc28d2f3"
-- The GnuPG release signing keys, the copies @main/gpgmepp uses (same
-- project, same release managers).
local signing_keys = {
	"6DAA6E64A76D2840571B4902528897B826403ADA", -- Werner Koch (dist signing 2020)
	"AC8E115BF73E2D8D47FA9908E98E9B2D19C6C8BD", -- Niibe Yutaka (GnuPG Release Key)
	"3B761AE4E63BF3519CE7D63BECB664CBE1332EEF", -- Alexander Kulbartsch (GnuPG Release Key)
	"D02AE49173BDAD56E4F88223707E56D3DEF4115C", -- Ingo Klöcker (Release Signing Key 2026)
	"02F38DFF731FF97CB039A1DA549E695E905BA208", -- GnuPG.com (Release Signing Key 2021)
	"1493269DE61F124AA69A316E3ADF34EBDBB200A4", -- GnuPG.com (Release Signing Key 2026)
}

-- QGpgME, the Qt bindings of GPGME (split out of gpgme 2 into their own
-- project, on @main/gpgmepp), as Arch Linux builds it: Qt 6 only, shared.
-- KDE PIM's crypto (libkleo, Kleopatra, KMail's messagelib) is built on it.
-- Arch Linux cherry-picks gpgmeqt commit 150b23c ("Fix parsing DNs that end
-- with a hex string"); that fix is already in this release (NEWS for 2.1.0,
-- src/dn.cpp), so there is nothing to apply. Upstream's tests run in test(),
-- as Fedora runs them.
--   main: libqgpgmeqt6
--   dev:  the headers, .so link and CMake package

metadata({
	name = "qgpgme",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Qt bindings for GPGME",
	website = "https://gnupg.org/software/gpgme/index.html",
	git = "https://github.com/gpg/gpgmeqt",
	license = "GPL-2.0-or-later",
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
		main = { "libqgpgmeqt6.so" },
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
			libs = { "libqgpgmeqt6.so.15" },
			hints = { dnf = "qgpgme-qt6", pacman = "qgpgme" },
		},
	},
	tags = { "qt", "qt6", "kde", "library", "gnupg", "crypto" },
	sources = {
		{
			url = "https://gnupg.org/ftp/gcrypt/qgpgme/qgpgme-" .. version .. ".tar.xz",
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
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/kde/qt6-base:dev",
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
					"zoi:@main/gpgmepp",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/kde/qgpgme",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/gnupg",
		},
	},
})

local src = "qgpgme-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libqgpgmeqt6.so",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-Do-not-read-past-the-end-of-an-empty-string.patch"
			# The default FreePG's patches give @core/gnupg.
			grep -qF 'QStringLiteral("gnupg")' "$SRC/tests/t-config.cpp"
			sed -i 's/QStringLiteral("gnupg")/QStringLiteral("openpgp")/' "$SRC/tests/t-config.cpp"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_WITH_QT5=OFF",
			"-DBUILD_WITH_QT6=ON",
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
		main = [[
			# Upstream's tests, as Fedora runs them, on Qt's offscreen platform
			# with a private home (and GnuPG home) and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			export GNUPGHOME="$HOME/.gnupg"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p -m 700 "$HOME" "$GNUPGHOME" "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			gpgconf --kill all || true
			# The staged files.
			test -e "$ROOT/usr/lib/libqgpgmeqt6.so.15"
			readelf -d "$ROOT/usr/lib/libqgpgmeqt6.so.15" | grep -q 'libgpgmepp\.so'
			readelf -d "$ROOT/usr/lib/libqgpgmeqt6.so.15" | grep -q 'libQt6Core\.so\.6'
			test ! -e "$ROOT/usr/lib/libqgpgmeqt6.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qgpgme-qt6/qgpgme/protocol.h"
			test -f "$ROOT/usr/include/qgpgme-qt6/QGpgME/Protocol"
			test -f "$ROOT/usr/lib/cmake/QGpgmeQt6/QGpgmeQt6Config.cmake"
			grep -q "$VER" "$ROOT/usr/lib/cmake/QGpgmeQt6/QGpgmeQt6ConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libqgpgmeqt6.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
