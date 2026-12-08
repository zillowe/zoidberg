local version = ZOI.VERSION or "021"
local sha512 = "2ae2a00a7cdfc5c74cc0cc8d7a4042eae9a0f78b83d8ead77fb2cb55f99095f463b6b2bb0aed3238eeb256e404f1427043f6bca5262b38cd19f0c3237d96a11b"
-- Release signing key (Michael Büsch), as listed by Arch Linux.
local signing_key = "757FAB7CED1814AE15B4836E5FB027474203454C"

metadata({
	name = "b43-fwcutter",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Firmware extractor for the b43 kernel module",
	website = "https://wireless.docs.kernel.org/en/latest/en/users/drivers/b43.html",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Michael Büsch and the b43 developers",
		website = "https://bues.ch/b43/fwcutter/",
	},
	bins = { "b43-fwcutter" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "b43-fwcutter" },
		hints = { dnf = "b43-fwcutter", pacman = "b43-fwcutter" },
	},
	tags = { "c", "cli", "firmware", "wireless" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "b43-fwcutter-" .. version .. ".tar.xz"
	cmd(
		[[
		base="https://bues.ch/b43/fwcutter"
		curl -sSfL --retry 3 --retry-all-errors "$base/b43-fwcutter-$VER.tar.xz" -o "b43-fwcutter-$VER.tar.xz"
		curl -sSfL --retry 3 --retry-all-errors "$base/b43-fwcutter-$VER.tar.xz.asc" -o "b43-fwcutter-$VER.tar.xz.asc"
		echo "$SHA512  b43-fwcutter-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "b43-fwcutter-$VER.tar.xz"]], opts)
end

function build()
	-- As Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "b43-fwcutter-$VER"
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "b43-fwcutter-$VER"
		install -Dm755 b43-fwcutter "$ROOT/usr/bin/b43-fwcutter"
		install -Dm644 b43-fwcutter.1 "$ROOT/usr/share/man/man1/b43-fwcutter.1"
	]],
		opts
	)

	zlicense("b43-fwcutter-" .. version .. "/COPYING")
end

function test()
	-- Lists the Broadcom driver files it can extract firmware from.
	cmd([["$ROOT/usr/bin/b43-fwcutter" --list]], opts)
	return true
end
