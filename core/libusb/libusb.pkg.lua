local version = ZOI.VERSION or "1.0.30"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"b14241bc499cdf353bb7fe02cea9a754b011f40ef0d0376ff8921f129f888b514d481e54c6aa380be04f655e027aaf4d6d9eba142b15758dea2e32f64af7b0c2"
-- Release signing key (Tormod Volden, libusb maintainer). Arch Linux builds
-- the git tag and lists no key; Gentoo verifies the release with the same
-- key (sec-keys/openpgp-keys-libusb). The hash matches Gentoo's Manifest
-- (sha512).
local signing_key = "C68187379B23DE9EFC46651E2C80FF56C6830A0E"

-- As Arch Linux builds it, with upstream's tests (moved from build() to
-- test()).

metadata({
	name = "libusb",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library that provides generic access to USB devices",
	website = "https://libusb.info/",
	git = "https://github.com/libusb/libusb",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libusb contributors",
		website = "https://libusb.info/",
	},
	provides = { "libusb-1.0.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libusb-1.0.so.0" },
		hints = { dnf = "libusb1", pacman = "libusb" },
	},
	tags = { "c", "library", "usb", "hardware" },
	sources = {
		{
			url = "https://github.com/libusb/libusb/releases/download/v" .. version .. "/libusb-" .. version .. ".tar.bz2",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			-- libudev
			"zoi:@core/systemd:libs",
		},
	},
})

local src = "libusb-" .. version

function build()
	-- Arch Linux's options (Arch builds the git tag and so runs autoreconf
	-- first; the release tarball ships its configure), and --as-needed
	-- linking.
	autotools.configure(src)
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run(
		[[
		cd "$SRC"
		install -vDm644 AUTHORS ChangeLog README -t "$ROOT/usr/share/doc/libusb/"
		# Libtool archives are not shipped (as with Arch's !libtool).
		rm -f "$ROOT"/usr/lib/libusb-1.0.la
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (the library's self tests with no device needed),
	-- as Arch Linux runs them; then a program built against the staged
	-- library reports the version it was built as.
	autotools.check(src)
	sh.run(
		[[
		w="$(mktemp -d "$PWD/libusb-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <libusb.h>
int main(void)
{
	const struct libusb_version *v = libusb_get_version();
	printf("%u.%u.%u\n", v->major, v->minor, v->micro);
	return 0;
}
C
		gcc -I"$ROOT/usr/include/libusb-1.0" t.c -o t -L"$ROOT/usr/lib" -lusb-1.0
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = "$VER"
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
