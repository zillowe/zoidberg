local version = ZOI.VERSION or "1.1.1.r87.gf4d2e5f"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- usbmuxd's last release (1.1.1, 2020) does not build with current
-- libplist (Arch Linux patches it); this is the git snapshot Alpine Linux
-- builds, 87 commits after the 1.1.1 tag. GitHub's archive of the commit;
-- the hash matches Alpine Linux's APKBUILD (sha512). Upstream signs nothing.
local commit = "f4d2e5fad43152f1ac1bdb804dfbd1cef5f0815b"
local sha512 =
	"6395e819568856d6a961cd6e9953a886533e58620c987882a3e37fc4391f1ff856eed45d07cef1b615a0cd35f3030efdbc04442d4afdc868d663437f1a61b9a7"

-- The USB multiplexing daemon iOS devices need for libimobiledevice and
-- upower, built as Arch Linux builds it (udev rules and the socket-activated
-- systemd unit, the usbmux system user from Arch's sysusers file, files/),
-- from the git snapshot above instead of the 1.1.1 tag with Arch's libplist
-- patch. The snapshot also handles Apple T2 bridges and failing transfers
-- better. Device pairing records go to /var/lib/lockdown.

metadata({
	name = "usbmuxd",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "USB multiplexing daemon for iOS devices",
	website = "https://libimobiledevice.org/",
	git = "https://github.com/libimobiledevice/usbmuxd",
	license = "GPL-2.0-only OR GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hector Martin, Nikias Bassen and the libimobiledevice project",
		website = "https://libimobiledevice.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "usbmuxd", pacman = "usbmuxd", apt = "usbmuxd" },
	},
	tags = { "c", "daemon", "apple", "ios", "usb" },
	sources = {
		{
			url = "https://github.com/libimobiledevice/usbmuxd/archive/" .. commit .. ".tar.gz",
			name = "usbmuxd-" .. commit .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/libusb",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@main/libimobiledevice:dev",
					"zoi:@main/libimobiledevice-glue:dev",
					"zoi:@main/libplist:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libusb",
			"zoi:@core/systemd",
			"zoi:@main/libimobiledevice",
			"zoi:@main/libimobiledevice-glue",
			"zoi:@main/libplist",
		},
	},
})

local src = "usbmuxd-" .. commit

function prepare()
	once.run("prepared", function()
		-- No git metadata: git-version-gen takes the version from
		-- RELEASE_VERSION.
		sh.run([[cd "$SRC" && RELEASE_VERSION=1.1.1 NOCONFIGURE=1 ./autogen.sh]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			RELEASE_VERSION=1.1.1 ./configure --prefix=/usr --sysconfdir=/etc \
				--localstatedir=/var --sbindir=/usr/bin \
				--with-udev --with-systemd \
				--with-udevrulesdir=/usr/lib/udev/rules.d \
				--with-systemdsystemunitdir=/usr/lib/systemd/system
		]],
			{ SRC = src }
		)
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	sh.run([[install -Dm644 "$PKGLUADIR/files/usbmuxd.sysusers" "$ROOT/usr/lib/sysusers.d/usbmuxd.conf"]])
	zlicense(src .. "/COPYING.GPLv2")
	zlicense(src .. "/COPYING.GPLv3")
end

function test()
	-- Upstream's checks (as Arch Linux runs them), then the staged files.
	autotools.check(src)
	sh.run([[
		"$ROOT/usr/bin/usbmuxd" --version | grep -q 'usbmuxd'
		ls "$ROOT"/usr/lib/udev/rules.d/*usbmuxd*.rules >/dev/null
		test -f "$ROOT/usr/lib/systemd/system/usbmuxd.service"
		grep -q 'usbmux' "$ROOT/usr/lib/sysusers.d/usbmuxd.conf"
		ls "$ROOT"/usr/share/man/man8/usbmuxd.8* >/dev/null
	]])
	return true
end
