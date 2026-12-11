local version = ZOI.VERSION or "3.12"
local sha512 =
	"10b17cf1dcdfa9ca0e5db91d62c4a079ebe9fd7eafa3aaebd4eb7e6206e4d753f348496622aa281e1bd7f7fcde65ce4a886dcc4acbb59332ef980f224197b4e4"
-- Release signing key (Jim Meyering), listed in the GNU keyring.
local signing_key = "155D3FC500C834486D1EEA677FD9FCCB000BEEEE"

metadata({
	name = "diffutils",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "Utility programs used for creating patch files",
	website = "https://www.gnu.org/software/diffutils",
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
	bins = { "cmp", "diff", "diff3", "sdiff" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "diff" },
		hints = { dnf = "diffutils", pacman = "diffutils" },
	},
	tags = { "c", "cli", "diff" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/diffutils/diffutils-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/diffutils/diffutils-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/diffutils/diffutils-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "diffutils-$VER"
		./configure \
			--prefix=/usr \
			--disable-gcc-warnings
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd([[make -C "diffutils-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("diffutils-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/diff" --version
	]],
		{ check = true }
	)
	return true
end
