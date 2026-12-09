local version = ZOI.VERSION or "1.17.0"
-- The release tarball from developers.yubico.com. The hash matches Arch
-- Linux's PKGBUILD (sha512); Gentoo builds GitHub's tag archive instead,
-- which is a different file.
local sha512 = "42da7eac4baa6e0c193a2fc2b42d86cbab45c4c7a79220b523c0b4ddc547bbd12b86b3fbbadd7a961e930417ca3026873fb7f0e72903976ca5dc70b445910b79"
-- Release signing key (Ludvig Michaelsson, whose signing subkey signed
-- 1.17.0), one of those Arch Linux lists; taken from keys.openpgp.org.
local signing_key = "78D997D53E9C0A2A205392ED14A19784723C9988"

metadata({
	name = "libfido2",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library functionality for FIDO2, including communication with a device over USB",
	website = "https://developers.yubico.com/libfido2/",
	git = "https://github.com/Yubico/libfido2",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Yubico AB",
		website = "https://developers.yubico.com/libfido2/",
	},
	bins = { "fido2-assert", "fido2-cred", "fido2-token" },
	provides = { "libfido2.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libfido2.so.1" },
		hints = { dnf = "libfido2", pacman = "libfido2" },
	},
	tags = { "c", "library", "fido2", "security", "authentication" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libcbor",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					-- libudev, the HID backend on Linux.
					"zoi:@core/systemd",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libcbor",
			"zoi:@core/openssl",
			"zoi:@core/systemd:libs",
			"zoi:@core/zlib",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "libfido2-" .. version .. ".tar.gz"
	cmd(
		[[
		base="https://developers.yubico.com/libfido2/Releases"
		curl -sSfL --retry 3 --retry-all-errors "$base/libfido2-$VER.tar.gz" -o "libfido2-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "$base/libfido2-$VER.tar.gz.sig" -o "libfido2-$VER.tar.gz.sig"
		echo "$SHA512  libfido2-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "libfido2-$VER.tar.gz"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD, plus no static library and no
	-- examples (they are not installed). As there, UDEV_RULES_DIR is left
	-- unset, so upstream's 70-u2f.rules is not installed: systemd's own
	-- 60-fido-id.rules tags FIDO devices. The HID backend is hidraw through libudev, so
	-- hidapi is not needed. The regression tests run with ctest, as
	-- Arch's check().
	cmd(
		[[
		cmake -S "libfido2-$VER" -B build -G Ninja \
			-DCMAKE_BUILD_TYPE=None \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_INSTALL_LIBDIR=lib \
			-Wno-dev \
			-DBUILD_STATIC_LIBS=OFF \
			-DBUILD_EXAMPLES=OFF
		cmake --build build
		ctest --test-dir build --output-on-failure
	]],
		opts
	)
end

function package()
	cmd([[DESTDIR="$ROOT" cmake --install build]], opts)

	local src = "libfido2-" .. version
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README.adoc")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libfido2.so.1"
		test -e "$ROOT/usr/lib/libfido2.so"
		test -f "$ROOT/usr/include/fido.h"
		test -f "$ROOT/usr/lib/pkgconfig/libfido2.pc"
		test ! -e "$ROOT/usr/lib/libfido2.a"
		# The tools need a FIDO2 device to do anything.
		for tool in fido2-assert fido2-cred fido2-token; do
			test -x "$ROOT/usr/bin/$tool"
		done
	]],
		opts
	)
	return true
end
