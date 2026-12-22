local version = ZOI.VERSION or "0.9.34"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the 0.9.34 tag, as Arch Linux downloads it; the hash
-- matches Alpine Linux's APKBUILD and Fedora's sources file (sha512).
-- Upstream signs nothing.
local sha512 =
	"19258a1f3571dffa068b3cbaa62459e50cdc37e5c778a889114f93f14c2e3ba08b78d0b7a2a72e34aa27780b131c8ccf302ccb3fb1de4c1dbfa7bdc2e9c9e7ac"

-- The IPP-over-USB daemon: modern USB printers and scanners speak IPP and
-- eSCL over USB, and ipp-usb makes them look like network devices (Avahi
-- announcements on localhost) for CUPS's driverless printing and
-- sane-airscan. Built as Arch Linux builds it, with Arch's patches
-- (patches/: the unit's ExecStart in /usr/bin with an [Install] section, no
-- build ID), the udev rule starting it when such a device is plugged in,
-- the configuration and the device quirks. The Go modules come from the
-- vendor directory of upstream's repository (in the archive), so nothing is
-- downloaded at build time.

metadata({
	name = "ipp-usb",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "IPP over USB daemon for driverless USB printers and scanners",
	website = "https://github.com/OpenPrinting/ipp-usb",
	git = "https://github.com/OpenPrinting/ipp-usb",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alexander Pevzner and OpenPrinting",
		website = "https://openprinting.github.io/",
	},
	bins = { "ipp-usb" },
	backup = { "${usrroot}/etc/ipp-usb/ipp-usb.conf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ipp-usb" },
		hints = { dnf = "ipp-usb", pacman = "ipp-usb", apt = "ipp-usb" },
	},
	tags = { "go", "daemon", "printing", "scanning", "usb" },
	sources = {
		{
			url = "https://github.com/OpenPrinting/ipp-usb/archive/" .. version .. ".tar.gz",
			name = "ipp-usb-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/go",
					"zoi:@core/libusb",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/avahi:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libusb",
			"zoi:@core/systemd",
			"zoi:@main/avahi",
		},
	},
})

local src = "ipp-usb-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/systemd-service.patch"
			patch -Np1 -i "$PKGLUADIR/patches/reproducible-build.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	sh.run(
		[[
		cd "$SRC"
		export GOPATH="$PWD/../gopath" GOMODCACHE="$PWD/../gopath/pkg/mod" GOPROXY=off
		export CGO_CPPFLAGS="${CPPFLAGS:-}" CGO_CFLAGS="${CFLAGS:-}"
		export CGO_CXXFLAGS="${CXXFLAGS:-}" CGO_LDFLAGS="${LDFLAGS:-}"
		# Arch Linux's GOFLAGS, without -mod=readonly (the makefile vendors).
		export GOFLAGS="-buildmode=pie -trimpath -ldflags=-linkmode=external -modcacherw"
		make
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		install -Dm755 ipp-usb "$ROOT/usr/bin/ipp-usb"
		install -Dm644 ipp-usb.conf "$ROOT/etc/ipp-usb/ipp-usb.conf"
		install -Dm644 systemd-udev/71-ipp-usb.rules "$ROOT/usr/lib/udev/rules.d/71-ipp-usb.rules"
		install -Dm644 systemd-udev/ipp-usb.service "$ROOT/usr/lib/systemd/system/ipp-usb.service"
		install -Dm644 ipp-usb.8 "$ROOT/usr/share/man/man8/ipp-usb.8"
		install -Dm644 ipp-usb-quirks/* -t "$ROOT/usr/share/ipp-usb/quirks"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	sh.run([[
		readelf -d "$ROOT/usr/bin/ipp-usb" | grep -q 'libavahi-client'
		grep -q 'ExecStart=/usr/bin/ipp-usb udev' "$ROOT/usr/lib/systemd/system/ipp-usb.service"
		ls "$ROOT"/usr/share/ipp-usb/quirks/*.conf >/dev/null
	]])
	return true
end
