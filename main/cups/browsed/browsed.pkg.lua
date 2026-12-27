local version = ZOI.VERSION or "2.1.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release), as Arch Linux downloads it,
-- pinned by the sha256 in Arch Linux's PKGBUILD (Fedora publishes a SHA-512
-- of the .tar.gz instead). Upstream signs nothing.
local sha256 = "d185169a74e6a5731b6bd74cba8d269f34e5c71cb71ef1841f2fa91637ba1d58"

-- The helper daemon that browses the network (DNS-SD through Avahi) for
-- remote CUPS queues and IPP printers and creates local queues for them, as
-- Arch Linux builds it: driverless printers only for the automatic setup, no
-- SysV init script, and upstream's systemd unit with cups-browsed in
-- /usr/bin.

metadata({
	name = "browsed",
	repo = "main/cups",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Helper daemon to browse the network for remote CUPS queues and IPP network printers",
	website = "https://github.com/OpenPrinting/cups-browsed",
	git = "https://github.com/OpenPrinting/cups-browsed",
	license = "Apache-2.0 WITH LLVM-exception",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "OpenPrinting",
		website = "https://openprinting.github.io/",
	},
	backup = { "${usrroot}/etc/cups/cups-browsed.conf" },
	replaces = { "@main/cups-browsed<=2.1.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "cups-browsed", pacman = "cups-browsed", apt = "cups-browsed" },
	},
	tags = { "c", "daemon", "printing", "cups", "mdns" },
	sources = {
		{
			url = "https://github.com/OpenPrinting/cups-browsed/releases/download/"
				.. version
				.. "/cups-browsed-"
				.. version
				.. ".tar.xz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/avahi:dev",
					"zoi:@main/cups:dev",
					"zoi:@main/libcupsfilters:dev",
					"zoi:@main/libppd:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@main/avahi",
			"zoi:@main/cups",
			"zoi:@main/cups:libs",
			"zoi:@main/libcupsfilters",
			"zoi:@main/libppd",
		},
	},
})

service({
	units = {
		systemd = { "cups-browsed.service" },
	},
})

local src = "cups-browsed-" .. version

function build()
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--sbindir=/usr/bin",
		"--localstatedir=/var",
		"--with-rcdir=no",
		"--enable-auto-setup-driverless-only",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run(
		[[
		install -Dm644 "$SRC/daemon/cups-browsed.service" "$ROOT/usr/lib/systemd/system/cups-browsed.service"
		sed -i 's|/usr/sbin/cups-browsed|/usr/bin/cups-browsed|' "$ROOT/usr/lib/systemd/system/cups-browsed.service"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/NOTICE")
end

function test()
	sh.run([[
		test -x "$ROOT/usr/bin/cups-browsed"
		test -x "$ROOT/usr/lib/cups/backend/implicitclass"
		grep -q 'ExecStart=/usr/bin/cups-browsed' "$ROOT/usr/lib/systemd/system/cups-browsed.service"
		test -f "$ROOT/etc/cups/cups-browsed.conf"
		ls "$ROOT"/usr/share/man/man8/cups-browsed.8* >/dev/null
	]])
	return true
end
