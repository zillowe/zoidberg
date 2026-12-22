local version = ZOI.VERSION or "0.99.38"
local sh = REQUIRE("sh")
-- GitHub's archive of the 0.99.38 tag, as Arch Linux downloads it; the hash
-- matches Alpine Linux's APKBUILD and Fedora's sources file (sha512).
-- Upstream signs nothing.
local sha512 =
	"4d8336d56d5493e694c4c17b0805c00e53d69939266e9278af7341d9dd4a205043876d0c88db58df62ee6ff07e1cf50d361b4a99f1b4c73eda5a74da0f95ecd1"

-- The SANE backend for driverless scanners (eSCL/AirScan and WSD), found
-- through Avahi and WS-Discovery, as Arch Linux builds it, with the airscan
-- discovery tool, the libsane-airscan.so link Arch adds and its
-- configuration. USB scanners speaking eSCL work through ipp-usb.

metadata({
	name = "sane-airscan",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "SANE backend for AirScan (eSCL) and WSD document scanners",
	website = "https://github.com/alexpevzner/sane-airscan",
	git = "https://github.com/alexpevzner/sane-airscan",
	license = "GPL-2.0-or-later WITH SANE-exception AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alexander Pevzner",
		website = "https://github.com/alexpevzner",
	},
	bins = { "airscan-discover" },
	backup = { "${usrroot}/etc/sane.d/airscan.conf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "airscan-discover" },
		hints = { dnf = "sane-airscan", pacman = "sane-airscan", apt = "sane-airscan" },
	},
	tags = { "c", "scanning", "sane", "escl", "network" },
	sources = {
		{
			url = "https://github.com/alexpevzner/sane-airscan/archive/" .. version .. ".tar.gz",
			name = "sane-airscan-" .. version .. ".tar.gz",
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
					"zoi:@core/gnutls",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/avahi:dev",
					"zoi:@main/sane:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gnutls",
			"zoi:@core/libjpeg-turbo",
			"zoi:@core/libpng",
			"zoi:@core/libtiff",
			"zoi:@core/libxml2",
			"zoi:@main/avahi",
			"zoi:@main/sane",
		},
		optional = {
			"zoi:@main/ipp-usb:for eSCL scanners on USB",
		},
	},
})

local src = "sane-airscan-" .. version

function build()
	sh.run([[make -C "$SRC" -j"$(nproc)"]], { SRC = src })
end

function package()
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		install -Dm644 "$SRC/README.md" "$ROOT/usr/share/doc/sane-airscan/README"
		ln -sf libsane-airscan.so.1 "$ROOT/usr/lib/sane/libsane-airscan.so"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's unit tests, then the staged backend.
	sh.run(
		[[
		make -C "$SRC" check
		test -e "$ROOT/usr/lib/sane/libsane-airscan.so.1"
		grep -q "^airscan" "$ROOT/etc/sane.d/dll.d/airscan"
		test -f "$ROOT/etc/sane.d/airscan.conf"
		test -x "$ROOT/usr/bin/airscan-discover"
	]],
		{ SRC = src }
	)
	return true
end
