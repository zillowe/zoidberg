local version = ZOI.VERSION or "1.0.30"
local sha512 = "b14241bc499cdf353bb7fe02cea9a754b011f40ef0d0376ff8921f129f888b514d481e54c6aa380be04f655e027aaf4d6d9eba142b15758dea2e32f64af7b0c2"
-- Release signing key (Tormod Volden, libusb maintainer). Arch Linux builds
-- the git tag and lists no key; Gentoo verifies the release with the same
-- key (sec-keys/openpgp-keys-libusb). The hash matches Gentoo's Manifest
-- (sha512).
local signing_key = "C68187379B23DE9EFC46651E2C80FF56C6830A0E"

metadata({
	name = "libusb",
	repo = "core",
	version = version,
	revision = "1",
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "libusb-" .. version .. ".tar.bz2"
	cmd(
		[[
		base="https://github.com/libusb/libusb/releases/download/v$VER"
		curl -sSfL --retry 3 --retry-all-errors "$base/libusb-$VER.tar.bz2" -o "libusb-$VER.tar.bz2"
		curl -sSfL --retry 3 --retry-all-errors "$base/libusb-$VER.tar.bz2.asc" -o "libusb-$VER.tar.bz2.asc"
		echo "$SHA512  libusb-$VER.tar.bz2" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "libusb-$VER.tar.bz2"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (which builds the git tag and so
	-- runs autoreconf first; the release tarball ships its configure).
	cmd(
		[[
		cd "libusb-$VER"
		./configure --prefix=/usr
		# As Arch Linux: prevent excessive overlinking due to libtool.
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make
		make check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "libusb-$VER"
		make DESTDIR="$ROOT" install
		install -vDm644 AUTHORS ChangeLog README -t "$ROOT/usr/share/doc/libusb/"
		# Libtool archives are not shipped (as with Arch's !libtool).
		rm -f "$ROOT"/usr/lib/libusb-1.0.la
	]],
		opts
	)

	zlicense("libusb-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libusb-1.0.so"
		test -e "$ROOT/usr/lib/libusb-1.0.so.0"
	]],
		opts
	)
	return true
end
