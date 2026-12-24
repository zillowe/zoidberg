local version = ZOI.VERSION or "4.10"
local sha512 = "20224df834b363ca1357024234bb93df3929c252c40c7ef3d23e78fc05177c7986e3145a5049d63db746a4dc2c97befb0324a87ea081507292ff6cd5383ee9db"
-- Release signing key (Jim Meyering), listed in the GNU keyring.
local signing_key = "155D3FC500C834486D1EEA677FD9FCCB000BEEEE"

metadata({
	name = "sed",
	repo = "core",
	version = version,
	revision = "7",
	debug = { sub_package = true },
	description = "GNU stream editor",
	website = "https://www.gnu.org/software/sed/",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = { "sed" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "sed" },
		hints = { dnf = "sed", pacman = "sed" },
	},
	tags = { "c", "cli", "text-processing" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/sed/sed-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/sed/sed-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/sed/sed-" .. version .. ".tar.xz",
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
					"zoi:@core/acl:dev",
					"zoi:@core/attr:dev",
					"zoi:@core/diffutils",
					"zoi:@core/gcc",
					"zoi:@core/libselinux",
					"zoi:@core/make",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/acl:libs",
			"zoi:@core/attr:libs",
			"zoi:@core/glibc",
			"zoi:@core/libselinux",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "sed-$VER"
		./configure \
			--prefix=/usr \
			--with-selinux
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd([[make -C "sed-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("sed-" .. version .. "/COPYING")
end

function test()
	-- Upstream's test suite, as Arch Linux's check() runs it; then the
	-- staged sed substitutes with an extended expression and edits a file
	-- in place.
	cmd(
		[[
		make -C "sed-$VER" check
		S="$ROOT/usr/bin/sed"
		"$S" --version | grep -qF "$VER"
		test "$(echo 'zoi 1.36' | "$S" -E 's/([a-z]+) ([0-9.]+)/\2-\1/')" = '1.36-zoi'
		printf 'one\ntwo\n' > sed-test.txt
		"$S" -i '2s/two/2/' sed-test.txt
		test "$(cat sed-test.txt)" = "$(printf 'one\n2')"
		rm -f sed-test.txt
	]],
		opts
	)
	return true
end
