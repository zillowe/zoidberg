local version = ZOI.VERSION or "9.3"
local sha512 = "b4a03717da6a3b9762eba83c6357a8d37adbc5ade14bd0241cb3157718f0d15f8743ad0d8f57041ddc3d6a8b21a1dff7457c64f5a7f77582c01533057e14d20b"
-- Release signing key (Benno Schulenberg), as listed by Arch Linux.
local signing_key = "168E6F4297BFD7A79AFD4496514BBE2EB8E1961F"
-- Releases live under a directory named after the major version (v9).
local major = string.match(version, "^(%d+)") or "9"

metadata({
	name = "nano",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Pico editor clone with enhancements",
	website = "https://www.nano-editor.org",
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
	bins = { "nano", "rnano" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "nano" },
		hints = { dnf = "nano", pacman = "nano" },
	},
	backup = {
		"${usrroot}/etc/nanorc",
	},
	tags = { "c", "cli", "editor" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/file",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/ncurses",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/file",
			"zoi:@core/glibc",
			"zoi:@core/ncurses",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, MAJOR = major } }

function prepare()
	local tarball = "nano-" .. version .. ".tar.xz"
	cmd(
		[[
		base="https://www.nano-editor.org/dist/v$MAJOR"
		curl -sSfL --retry 3 --retry-all-errors "$base/nano-$VER.tar.xz" -o "nano-$VER.tar.xz"
		curl -sSfL --retry 3 --retry-all-errors "$base/nano-$VER.tar.xz.asc" -o "nano-$VER.tar.xz.asc"
		echo "$SHA512  nano-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "nano-$VER.tar.xz"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "nano-$VER"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--enable-color \
			--enable-nanorc \
			--enable-multibuffer
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "nano-$VER"
		make DESTDIR="$ROOT" install
		install -DTm644 doc/sample.nanorc "$ROOT/etc/nanorc"
	]],
		opts
	)

	zlicense("nano-" .. version .. "/COPYING")
end

function test()
	cmd([["$ROOT/usr/bin/nano" --version]], opts)
	return true
end
