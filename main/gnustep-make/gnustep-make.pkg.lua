local version = ZOI.VERSION or "2.9.4"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNUstep's release tarball; the hash matches Fedora's sources file
-- (sha512). Arch Linux builds the same tag from git. GNUstep signs its
-- releases with a DSA-1024 key (83AAE47CE829A4146EF83420CA868D4C99149679),
-- which Zoi rejects, so the tarball is pinned by hash.
local sha512 =
	"50c8711e4aa866bb0dfba913b04cfe4ba2eba33e1aec813c5b83b86fdc04657f761341e9eb9c30a6df3642368179ea9e5f5418e054b870829ea9f7a6ed4fef99"

-- GNUstep Make, the makefile framework (and GNUstep.sh environment,
-- gnustep-config) that GNUstep libraries and programs build with, as
-- Arch Linux builds it: the FHS layout under /usr, /etc/GNUstep for its
-- configuration, the administrative tool directories in /usr/bin, and
-- native Objective-C exceptions (GCC's Objective-C compiler and libobjc,
-- @core/gcc). gnustep-base (@main/gnustep-base) and The Unarchiver
-- (@main/unarchiver) are built with it.

metadata({
	name = "gnustep-make",
	repo = "main",
	version = version,
	revision = "1",
	description = "The GNUstep make package",
	website = "https://www.gnustep.org",
	git = "https://github.com/gnustep/tools-make",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNUstep developers",
		website = "https://www.gnustep.org",
	},
	bins = { "gnustep-config", "openapp", "debugapp", "opentool", "gnustep-tests" },
	backup = { "${usrroot}/etc/GNUstep/GNUstep.conf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "gnustep-config" },
		hints = { dnf = "gnustep-make", pacman = "gnustep-make", apt = "gnustep-make" },
	},
	tags = { "make", "build-system", "objective-c", "gnustep" },
	sources = {
		{
			url = "https://ftp.gnustep.org/pub/gnustep/core/gnustep-make-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc:gcc-objc",
					"zoi:@core/gcc:libobjc",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			-- the scripts and GNUstep.sh
			"zoi:@core/bash",
			"zoi:@core/gcc:gcc-objc",
			"zoi:@core/gcc:libobjc",
			"zoi:@core/make",
		},
	},
})

local src = "gnustep-make-" .. version

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: the administrative tool directories in /usr/bin.
		sh.run(
			[[
			cd "$SRC"
			for i in GNUSTEP_SYSTEM_ADMIN_TOOLS GNUSTEP_NETWORK_ADMIN_TOOLS GNUSTEP_LOCAL_ADMIN_TOOLS; do
				sed -i "s|@$i@|/usr/bin|g" GNUstep.conf.in GNUstep-strict-v2.conf.in \
					filesystem.sh.in filesystem.csh.in filesystem.make.in
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	autotools.configure(src, {
		"--sbindir=/usr/bin",
		"--sysconfdir=/etc/GNUstep",
		"--enable-native-objc-exceptions",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README")
	zdoc(src .. "/NEWS")
end

function test()
	-- Upstream has no tests of its own: the staged makefiles and
	-- configuration describe the FHS layout, native exceptions are on,
	-- and the admin tools point at /usr/bin.
	sh.run([[
		M="$ROOT/usr/share/GNUstep/Makefiles"
		test -f "$M/GNUstep.sh"
		test -f "$M/common.make"
		grep -q '^GNUSTEP_SYSTEM_ADMIN_TOOLS=/usr/bin' "$ROOT/etc/GNUstep/GNUstep.conf"
		grep -q '^GNUSTEP_MAKEFILES=/usr/share/GNUstep/Makefiles' "$ROOT/etc/GNUstep/GNUstep.conf"
		grep -q 'USE_OBJC_EXCEPTIONS.*yes' "$M/config.make"
		test -x "$ROOT/usr/bin/gnustep-config"
	]])
	return true
end
