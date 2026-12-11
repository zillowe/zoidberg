local version = ZOI.VERSION or "2.73"
local sha512 =
	"be051d542f9bd93752eccbdc9b1f3cf1fa4069a153ef34edd5303bfdf162e24d56e33e70df1b978cebb8d1139a82417bb8299cfe6c38cff8613040a829cc624f"
-- Release signing key (Zack Weinberg), listed in Arch Linux's validpgpkeys.
local signing_key = "82F854F3CE73174B8B63174091FCC32B6769AA64"

metadata({
	name = "autoconf",
	repo = "core",
	version = version,
	revision = "4",
	description = "A GNU tool for automatically configuring source code",
	website = "https://www.gnu.org/software/autoconf",
	license = "GPL-2.0-or-later AND GPL-3.0-or-later WITH Autoconf-exception-3.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = {
		"autoconf",
		"autoheader",
		"autom4te",
		"autoreconf",
		"autoscan",
		"autoupdate",
		"ifnames",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "autoconf" },
		hints = { dnf = "autoconf", pacman = "autoconf" },
	},
	tags = { "perl", "build-tool", "autoconf", "m4" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/autoconf/autoconf-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/autoconf/autoconf-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/autoconf/autoconf-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/m4",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/diffutils",
			"zoi:@core/gawk",
			"zoi:@core/m4",
			"zoi:@core/perl",
		},
	},
})

local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "autoconf-$VER"
		./configure --prefix=/usr
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "autoconf-$VER" DESTDIR="$ROOT" install

		# Don't ship the GNU coding standards manual
		rm -f "$ROOT/usr/share/info/standards.info"
	]],
		opts
	)

	zlicense("autoconf-" .. version .. "/COPYING")
	zlicense("autoconf-" .. version .. "/COPYINGv3")
	zlicense("autoconf-" .. version .. "/COPYING.EXCEPTION")
end

function test()
	-- autoconf loads its data from /usr/share/autoconf.
	cmd(
		[[
		test -x "$ROOT/usr/bin/autoconf"
		test -x "$ROOT/usr/bin/autom4te"
	]],
		{ check = true }
	)
	return true
end
