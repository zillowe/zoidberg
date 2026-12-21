local version = ZOI.VERSION or "4.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The kernel.org release tarball; the hash matches Fedora's sources file
-- (sha512). kernel.org signs the uncompressed tar (.tar.sign), which Zoi
-- cannot verify against the compressed download.
local sha512 =
	"4f621de0a33730e19ad4080fc52be7231572efe15f77fd69996a077c8ea42339231311a9c4b7d04ec4ab59f350495d21d561513213f7122a2d3826f5059822f3"

-- Tools for I2C/SMBus devices (i2cdetect, i2cget, i2cset, i2cdump,
-- i2ctransfer, decode-dimms, eeprog), libi2c and the Python smbus module,
-- as Arch Linux builds them, with Arch's files (files/): the i2c group
-- (sysusers), a udev rule giving it access to /dev/i2c-*, and i2c-dev
-- loaded at boot. ddcutil uses libi2c's /dev/i2c-* access for monitor
-- control; add users to the i2c group to use it without root.

metadata({
	name = "i2c-tools",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools and library for I2C and SMBus devices",
	website = "https://i2c.wiki.kernel.org/index.php/I2C_Tools",
	git = "https://git.kernel.org/pub/scm/utils/i2c-tools/i2c-tools.git",
	-- The tools GPL-2.0-or-later, libi2c LGPL-2.1-or-later.
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jean Delvare and the i2c-tools contributors",
		website = "https://i2c.wiki.kernel.org/index.php/I2C_Tools",
	},
	bins = { "i2cdetect", "i2cdump", "i2cget", "i2cset", "i2ctransfer", "decode-dimms", "eeprog" },
	provides = { "libi2c.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libi2c.so.0" },
		commands = { "i2cdetect" },
		hints = { dnf = "i2c-tools", pacman = "i2c-tools", apt = "i2c-tools" },
	},
	tags = { "c", "cli", "hardware", "i2c", "library" },
	sources = {
		{
			url = {
				"https://www.kernel.org/pub/software/utils/i2c-tools/i2c-tools-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/software/utils/i2c-tools/i2c-tools-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			-- decode-dimms and the other Perl scripts.
			"zoi:@core/perl",
			"zoi:@core/systemd",
		},
		optional = {
			"zoi:@core/python:for the smbus module",
		},
	},
})

local src = "i2c-tools-" .. version

function build()
	sh.run([[make -C "$SRC" EXTRA=eeprog -j"$(nproc)"]], { SRC = src })
	python.build(src .. "/py-smbus")
end

function package()
	sh.run(
		[[
		make -C "$SRC" EXTRA=eeprog PREFIX="$ROOT/usr" sbindir="$ROOT/usr/bin" install
		rm -f "$ROOT"/usr/lib/libi2c.a
		install -Dm644 "$PKGLUADIR/files/i2c-tools.sysusers" "$ROOT/usr/lib/sysusers.d/i2c-tools.conf"
		install -Dm644 "$PKGLUADIR/files/45-i2c-tools.rules" "$ROOT/usr/lib/udev/rules.d/45-i2c-tools.rules"
		install -Dm644 "$PKGLUADIR/files/i2c-tools.conf" "$ROOT/usr/lib/modules-load.d/i2c-tools.conf"
	]],
		{ SRC = src }
	)
	python.install(src .. "/py-smbus")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LGPL")
end

function test()
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/i2cdetect" -V 2>&1 | grep -F "$VER"
		test -x "$ROOT/usr/bin/eeprog"
		test -e "$ROOT/usr/lib/libi2c.so.0"
		test -f "$ROOT/usr/include/i2c/smbus.h"
		ls "$ROOT"/usr/share/man/man8/i2cdetect.8* >/dev/null
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c 'import smbus; smbus.SMBus'
	]], { VER = version })
	return true
end
