local version = ZOI.VERSION or "2.26"
local sha512 = "067dfea41a327cacd376771168bedc3c3db6dd2f72cc7875119a2941567464f21c7f1725d15c4d734118770e3e664c3da029f71782e2d243504ec17e3fa0c144"
-- Release signing key (Carlo Wood), listed in the GNU keyring.
local signing_key = "8020B2666305EE2FD53E6827C155A4EEE4E527A2"

metadata({
	name = "which",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A utility to show the full path of commands",
	website = "https://savannah.gnu.org/projects/which/",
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
	bins = { "which" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "which" },
		hints = { dnf = "which", pacman = "which" },
	},
	tags = { "c", "cli" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "which-" .. version .. ".tar.gz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://ftpmirror.gnu.org/gnu/which" \
				"https://mirrors.kernel.org/gnu/which" \
				"https://ftp.gnu.org/gnu/which"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "which-$VER.tar.gz"
		fetch "which-$VER.tar.gz.sig"
		echo "$SHA512  which-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "which-$VER.tar.gz"]], opts)
end

function build()
	cmd(
		[[
		cd "which-$VER"
		./configure --prefix=/usr
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd([[make -C "which-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("which-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/which" sh
	]],
		{ check = true }
	)
	return true
end
