local version = ZOI.VERSION or "2.8.1"
local sha512 = "344cad0f3a19a651c8f0188c89402018c65406b106adecdfec52df4359046ca5d86a70ce8d7943f8c41deed79918291b0a86bfa57dcec2c0aa2b4bbca6edc698"
-- Release signing key (Andreas Gruenbacher), from upstream's keyring.
local signing_key = "259B3792B3D6D319212CC4DCD5BF9FEB0313653A"

metadata({
	name = "patch",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "A utility to apply patch files to original sources",
	website = "https://www.gnu.org/software/patch/",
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
	bins = { "patch" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "patch" },
		hints = { dnf = "patch", pacman = "patch" },
	},
	tags = { "c", "cli", "diff", "patch" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/patch/patch-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/patch/patch-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/patch/patch-" .. version .. ".tar.xz",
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
					-- Arch packaging assumes the base-devel group
					"zoi:@core/attr:dev",
					"zoi:@core/ed",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/attr:libs",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "patch-$VER"
		./configure --prefix=/usr
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "patch-$VER" DESTDIR="$ROOT" install
	]],
		opts
	)

	zlicense("patch-" .. version .. "/COPYING")
end

function test()
	-- Upstream's test suite, as Arch Linux's check() runs it; then the
	-- staged patch applies a unified diff, reverses it, and rejects a hunk
	-- that does not match.
	cmd(
		[[
		make -C "patch-$VER" check
		P="$ROOT/usr/bin/patch"
		"$P" --version | grep -qF "GNU patch $VER"
		w="$(mktemp -d "$PWD/patch-test.XXXXXX")"
		cd "$w"
		printf 'one\ntwo\nthree\n' > a
		printf 'one\n2\nthree\n' > b
		diff -u a b > d || true
		cp a work
		"$P" -s work d
		cmp work b
		"$P" -s -R work d
		cmp work a
		printf 'other\n' > bad
		if "$P" -s -f bad d >/dev/null 2>&1; then
			echo "patch applied a hunk that does not match" >&2
			exit 1
		fi
		test -f bad.rej
		cd - >/dev/null
		rm -rf "$w"
	]],
		opts
	)
	return true
end
