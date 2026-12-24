local version = ZOI.VERSION or "1.17.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- The release tarball from developers.yubico.com. The hash matches Arch
-- Linux's PKGBUILD (sha512); Gentoo builds GitHub's tag archive instead,
-- which is a different file.
local sha512 =
	"42da7eac4baa6e0c193a2fc2b42d86cbab45c4c7a79220b523c0b4ddc547bbd12b86b3fbbadd7a961e930417ca3026873fb7f0e72903976ca5dc70b445910b79"
-- Release signing key (Ludvig Michaelsson, whose signing subkey signed
-- 1.17.0), one of those Arch Linux lists; taken from keys.openpgp.org.
local signing_key = "78D997D53E9C0A2A205392ED14A19784723C9988"

metadata({
	name = "libfido2",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		{
			url = "https://developers.yubico.com/libfido2/Releases/libfido2-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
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

local src = "libfido2-" .. version

function build()
	-- Options follow Arch Linux's PKGBUILD, plus no static library and no
	-- examples (they are not installed). As there, UDEV_RULES_DIR is left
	-- unset, so upstream's 70-u2f.rules is not installed: systemd's own
	-- 60-fido-id.rules tags FIDO devices. The HID backend is hidraw through
	-- libudev, so hidapi is not needed.
	cmake.configure(src, "build", { "-Wno-dev", "-DBUILD_STATIC_LIBS=OFF", "-DBUILD_EXAMPLES=OFF" })
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README.adoc")
end

function test()
	-- Upstream's regression tests (against mock devices), as Arch's
	-- check() runs them, moved here from build(); then the staged files
	-- and tools (which need a FIDO2 device to do anything).
	cmake.test("build")
	sh.run([[
		test -e "$ROOT/usr/lib/libfido2.so.1"
		test -f "$ROOT/usr/include/fido.h"
		test -f "$ROOT/usr/lib/pkgconfig/libfido2.pc"
		test ! -e "$ROOT/usr/lib/libfido2.a"
		for tool in fido2-assert fido2-cred fido2-token; do
			test -x "$ROOT/usr/bin/$tool"
		done
	]])
	return true
end
