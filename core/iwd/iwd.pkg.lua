local version = ZOI.VERSION or "3.12"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"47ac85452d28ab238474b1f724383aca362bac41caa5ade6b34f5b53d43a7c4eacf3d6a2a6d4c7f39080bd041cc823f9b1de343c855249c45b342d37f1f084a7"

-- As Arch Linux builds it, with its patches and its unit tests (moved from
-- build() to test()).
metadata({
	name = "iwd",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "Internet Wireless Daemon",
	website = "https://iwd.wiki.kernel.org/",
	git = "https://git.kernel.org/pub/scm/network/wireless/iwd.git",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation and the iwd contributors",
		website = "https://git.kernel.org/pub/scm/network/wireless/iwd.git",
	},
	-- The daemons (iwd, ead) are in /usr/lib/iwd and run by systemd.
	bins = { "iwctl", "iwmon", "hwsim" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	backup = { "${usrroot}/etc/iwd/main.conf" },
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "iwctl" },
		hints = { dnf = "iwd", pacman = "iwd" },
	},
	tags = { "c", "daemon", "wireless", "networking" },
	sources = {
		-- The pinned sha512 vouches for the tarball: upstream's signing key is
		-- bound with SHA-1, which Zoi's OpenPGP policy rejects.
		{
			url = {
				"https://cdn.kernel.org/pub/linux/network/wireless/iwd-" .. version .. ".tar.xz",
				"https://www.kernel.org/pub/linux/network/wireless/iwd-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/linux/network/wireless/iwd-" .. version .. ".tar.xz",
			},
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
					"zoi:@core/dbus",
					"zoi:@core/ell",
					"zoi:@core/libtool",
					"zoi:@core/gcc",
					"zoi:@core/linux-api-headers",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- rst2man, for the manual pages.
					"zoi:@core/python",
					"zoi:@core/python/docutils",
					"zoi:@core/readline",
					"zoi:@core/systemd",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/dbus",
			"zoi:@core/ell",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/readline",
		},
		-- As Arch Linux: iwctl runs the qrencode command for DPP.
		optional = {
			"zoi:@core/qrencode: showing the QR code once DPP is started (iwctl)",
		},
	},
})

local src = "iwd-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# Arch Linux's patches: D-Bus access for the "network" group
			# instead of Debian's "netdev" (0001), and the fixes for the
			# 2026-08 iwd vulnerabilities (0002-0005).
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
			# As Arch Linux: unit/test-storage needs the kernel's AES-CTR
			# (AF_ALG), which build sandboxes may not offer, so it is dropped
			# from Makefile.am and the build system regenerated.
			sed -i 's:unit/test-storage::' Makefile.am
			autoreconf -fi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Options follow Arch Linux's PKGBUILD: the system ell, the wired
	-- authentication daemon (ead), oFono and hwsim support, no developer
	-- tools. The client (iwctl) is built by default.
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--localstatedir=/var",
		"--libexecdir=/usr/lib/iwd",
		"--enable-external-ell",
		"--enable-wired",
		"--enable-ofono",
		"--enable-hwsim",
		"--disable-tools",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	zcp("${pkgluadir}/files/main.conf", "${usrroot}/etc/iwd/main.conf")
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README")
	zdoc(src .. "/ChangeLog")
end

function test()
	-- Upstream's unit tests (crypto, EAPOL, WSC, ...), as Arch Linux runs
	-- them; then the staged daemons, units and D-Bus policy.
	autotools.check(src)
	sh.run([[
		test -x "$ROOT/usr/lib/iwd/ead"
		test -f "$ROOT/usr/lib/systemd/system/iwd.service"
		grep -qx 'AddressRandomization=network' "$PKGLUADIR/files/main.conf"
		grep -q 'group="network"' "$ROOT/usr/share/dbus-1/system.d/iwd-dbus.conf"
		"$ROOT/usr/lib/iwd/iwd" --version
		# iwctl has no --version option.
		test -x "$ROOT/usr/bin/iwctl"
		ls "$ROOT"/usr/share/man/man8/iwd.8* >/dev/null
	]])
	return true
end
