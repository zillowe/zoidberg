local version = ZOI.VERSION or "2.3.12"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature.
local sha512 =
	"75bfc4f20f845e95e353c6c3e9d0c30b8e3e83c32897c649ec9b79607c02778ba990cbb4253461c01aeb54a4277b66f892a138285efff05ab10202e34fc19cc6"
-- Harald Sitter (listed by Arch Linux), whose subkey signed 2.3.12.
-- keys.openpgp.org serves the key without its user IDs, so the committed
-- copy is keyserver.ubuntu.com's (bound with SHA-512).
local signing_keys = {
	"CB9387521E1EE0127DA804843FDBB55084CC5D84",
}

-- Arch Linux's qca-qt6 (the Qt 6 half of its qca pkgbase): QCA with
-- Core5Compat, installed in Qt's prefix (qcatool-qt6 and mozcerts-qt6 in
-- /usr/lib/qt6/bin, the crypto plugins in /usr/lib/qt6/plugins/crypto).
-- The plugins, listed so none is silently dropped: OpenSSL, NSS,
-- libgcrypt, Cyrus SASL, GnuPG (through gpg), the logger, the soft store,
-- Botan (Botan 3) and PKCS#11 (pkcs11-helper). The unit tests stay off, as
-- Arch Linux builds it; the staged qcatool lists the providers and hashes
-- with them instead. Split as Fedora splits the Botan and PKCS#11 plugins
-- (Arch Linux ships them in qca-qt6, with their libraries optional):
--   main:   libqca-qt6, the other plugins, the tools and the manual page
--   dev:    the headers, .so link and CMake files
--   botan:  the Botan plugin
--   pkcs11: the PKCS#11 plugin

metadata({
	name = "qca-qt6",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Qt Cryptographic Architecture",
	website = "https://userbase.kde.org/QCA",
	git = "https://invent.kde.org/libraries/qca",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Justin Karneges and the KDE Community",
		website = "https://userbase.kde.org/QCA",
	},
	sub_packages = { "main", "dev", "botan", "pkcs11" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		botan = {},
		pkcs11 = {},
	},
	sub_provides = {
		main = { "libqca-qt6.so" },
		dev = {},
		botan = {},
		pkcs11 = {},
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
			libs = { "libqca-qt6.so.2" },
			hints = { dnf = "qca-qt6", pacman = "qca-qt6", apt = "libqca-qt6-2" },
		},
		botan = {
			files = { "/usr/lib/qt6/plugins/crypto/libqca-botan.so" },
			hints = { dnf = "qca-qt6-botan", pacman = "qca-qt6" },
		},
		pkcs11 = {
			files = { "/usr/lib/qt6/plugins/crypto/libqca-pkcs11.so" },
			hints = { dnf = "qca-qt6-pkcs11", pacman = "qca-qt6" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "crypto" },
	sources = {
		{
			url = "https://download.kde.org/stable/qca/" .. version .. "/qca-" .. version .. ".tar.xz",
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
					"zoi:@core/cyrus-sasl:libs",
					"zoi:@core/gcc",
					"zoi:@core/libgcrypt",
					"zoi:@core/ninja",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@main/botan:dev",
					"zoi:@main/kde/qt6-5compat:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/pkcs11-helper:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/ca-certificates",
					"zoi:@core/cyrus-sasl:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libgcrypt",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/openssl",
					"zoi:@main/kde/qt6-5compat",
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@core/gnupg: GnuPG plugin",
					"zoi:@main/kde/qca-qt6:botan: Botan plugin",
					"zoi:@main/kde/qca-qt6:pkcs11: PKCS#11 plugin",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qca-qt6",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
			botan = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/botan",
					"zoi:@main/kde/qca-qt6",
					"zoi:@main/kde/qt6-base",
				},
			},
			pkcs11 = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/openssl",
					"zoi:@main/kde/qca-qt6",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/pkcs11-helper",
				},
			},
		},
	},
})

local src = "qca-" .. version
local dev_files = {
	"usr/include/qt6/Qca-qt6",
	"usr/lib/libqca-qt6.so",
	"usr/lib/cmake",
}
-- The plugin sub-packages.
local plugin_files = {
	botan = { "usr/lib/qt6/plugins/crypto/libqca-botan.so" },
	pkcs11 = { "usr/lib/qt6/plugins/crypto/libqca-pkcs11.so" },
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DQT6=ON",
			"-DBUILD_TESTS=OFF",
			"-DQCA_INSTALL_IN_QT_PREFIX=ON",
			"-DQCA_MAN_INSTALL_DIR=/usr/share/man",
			"-DBUILD_PLUGINS=botan;cyrus-sasl;gcrypt;gnupg;logger;nss;ossl;pkcs11;softstore",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		for _, paths in pairs(plugin_files) do
			files.remove(paths)
		end
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	else
		files.keep(plugin_files[sub])
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged qcatool finds the staged providers and hashes with
		-- OpenSSL's.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib" QT_PLUGIN_PATH="$ROOT/usr/lib/qt6/plugins"
			p="$ROOT/usr/lib/qt6/plugins/crypto"
			for f in ossl nss gcrypt cyrus-sasl gnupg logger softstore; do test -f "$p/libqca-$f.so"; done
			"$ROOT/usr/lib/qt6/bin/qcatool-qt6" plugins | grep -q 'qca-ossl'
			test ! -e "$p/libqca-botan.so"
			test ! -e "$p/libqca-pkcs11.so"
			ls "$ROOT"/usr/share/man/man1/qcatool-qt6.1* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6/Qca-qt6/QtCrypto/qca.h"
			test -f "$ROOT/usr/lib/cmake/Qca-qt6/Qca-qt6Config.cmake"
			test -L "$ROOT/usr/lib/libqca-qt6.so"
		]],
		botan = [[readelf -d "$ROOT/usr/lib/qt6/plugins/crypto/libqca-botan.so" | grep -q 'libbotan-3']],
		pkcs11 = [[readelf -d "$ROOT/usr/lib/qt6/plugins/crypto/libqca-pkcs11.so" | grep -q 'libpkcs11-helper']],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
