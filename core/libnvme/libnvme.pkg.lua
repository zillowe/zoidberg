local version = ZOI.VERSION or "1.16.2"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Upstream publishes no release tarball, so this is GitHub's archive of the
-- v1.16.2 tag, as Arch Linux and Alpine Linux build it; the hash matches
-- Alpine's APKBUILD (and Gentoo's Manifest). Upstream signs nothing.
local sha512 =
	"e3a4b6d4906e7dc5f894042adc6490bc7e71bf096d39f216c8c742bc5c527a701a87cb3ee8eea305fa557d1b312513c3394f7d6030000e320a2d668c53215fb5"

-- The libnvme 1.x library (libnvme.so.1 and libnvme-mi.so.1, headers in
-- /usr/include/nvme), which NetworkManager 1.58's NBFT support looks for.
-- @core/nvme-cli 3.x carries its own successor, libnvme3 (libnvme3.so.1,
-- headers in /usr/include/libnvme3, pkg-config libnvme3), which does not
-- clash with these files, as Arch Linux ships both.
-- Built as Arch Linux builds it (D-Bus for the MI-over-MCTP endpoints,
-- OpenSSL, json-c, keyutils), except: the manual pages are the prebuilt ones
-- from the tag (Arch regenerates them); no Python bindings (Arch's build
-- picks them up only because Python and SWIG happen to be installed; none
-- of its dependents use them); no examples.

metadata({
	name = "libnvme",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C library for NVM Express on Linux (1.x API)",
	website = "https://github.com/linux-nvme/libnvme",
	git = "https://github.com/linux-nvme/libnvme",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The linux-nvme contributors",
		website = "https://github.com/linux-nvme",
	},
	provides = { "libnvme.so", "libnvme-mi.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnvme.so.1", "libnvme-mi.so.1" },
		hints = { dnf = "libnvme", pacman = "libnvme", apt = "libnvme1t64" },
	},
	tags = { "c", "library", "nvme", "storage" },
	sources = {
		{
			url = "https://github.com/linux-nvme/libnvme/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "libnvme-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/json-c",
					"zoi:@core/keyutils",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					-- scripts/kernel-doc, which the kdoc test runs.
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/dbus",
			"zoi:@core/glibc",
			"zoi:@core/json-c",
			"zoi:@core/keyutils",
			"zoi:@core/openssl",
		},
	},
})

local src = "libnvme-" .. version

function build()
	meson.setup(src, "build", {
		"-Ddocs=man",
		"-Ddocs-build=false",
		"-Dexamples=false",
		"-Dtests=true",
		"-Dpython=disabled",
		"-Dopenssl=enabled",
		"-Djson-c=enabled",
		"-Dkeyutils=enabled",
		"-Dlibdbus=enabled",
		"-Dliburing=disabled",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's unit tests (no NVMe device needed), then the staged
	-- library and its pkg-config files, which NetworkManager's build reads.
	meson.test("build")
	sh.run([[
		test -e "$ROOT/usr/lib/libnvme.so.1"
		test -e "$ROOT/usr/lib/libnvme-mi.so.1"
		test -f "$ROOT/usr/include/libnvme.h"
		test -f "$ROOT/usr/include/nvme/nbft.h"
		readelf -d "$ROOT/usr/lib/libnvme-mi.so.1" | grep -q 'libdbus-1'
		pkg-config --print-errors --with-path="$ROOT/usr/lib/pkgconfig" \
			--atleast-version=1.5 libnvme
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libnvme-mi
		ls "$ROOT"/usr/share/man/man2/nvme_*.2* >/dev/null
	]])
	return true
end
