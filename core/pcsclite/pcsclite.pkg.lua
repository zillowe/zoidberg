local version = ZOI.VERSION or "2.5.5"
-- The release tarball (Arch Linux builds the signed git tag). No
-- distribution publishes a sha512 for 2.5.5 yet (Gentoo and Alpine are at
-- older releases), so this one was computed from the download, whose
-- upstream signature was checked against the key below.
local sha512 = "cb235b12cd242ad562692cb72c4f0d7df11cc504739c11f7c2bc46587fca3ff257840cbe18a5eeceddd68ba018f39ee015b359c1b0de0d6422eb62855ddf4f87"
-- Release signing key (Ludovic Rousseau), as listed by Arch Linux.
local signing_key = "F5E11B9FFE911146F41D953D78A1B4DFE8F9C57E"

metadata({
	name = "pcsclite",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "PC/SC Architecture smartcard middleware library",
	website = "https://pcsclite.apdu.fr/",
	git = "https://github.com/LudovicRousseau/PCSC",
	-- As Arch Linux: most of it is BSD-3-Clause; src/spy/ and UnitaryTests/
	-- are GPL-3.0-or-later, src/auth.* BSD-2-Clause and src/simclist.* 0BSD.
	license = "BSD-3-Clause AND GPL-3.0-or-later AND BSD-2-Clause AND 0BSD",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ludovic Rousseau and David Corcoran",
		website = "https://pcsclite.apdu.fr/",
	},
	bins = { "pcsc-spy", "pcscd" },
	provides = { "libpcsclite.so", "libpcsclite_real.so", "libpcscspy.so" },
	backup = { "${usrroot}/etc/default/pcscd" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libpcsclite.so.1" },
		hints = { dnf = "pcsc-lite-libs", pacman = "pcsclite" },
	},
	tags = { "c", "library", "smartcard", "security" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					-- pod2man, for the pcsc-spy man page.
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/systemd:libs",
		},
		optional = {
			"zoi:@core/python:for pcsc-spy, the API call trace logger",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "pcsc-lite-" .. version .. ".tar.xz"
	cmd(
		[[
		base="https://pcsclite.apdu.fr/files"
		curl -sSfL --retry 3 --retry-all-errors "$base/pcsc-lite-$VER.tar.xz" -o "pcsc-lite-$VER.tar.xz"
		curl -sSfL --retry 3 --retry-all-errors "$base/pcsc-lite-$VER.tar.xz.asc" -o "pcsc-lite-$VER.tar.xz.asc"
		echo "$SHA512  pcsc-lite-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "pcsc-lite-$VER.tar.xz"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD, without polkit (not in Zoidberg
	-- yet; Alpine Linux builds without it too): any local user may then
	-- talk to pcscd, as before pcsc-lite 1.8.
	cmd(
		[[
		# pod2man (for the pcsc-spy man page) is in perl's core_perl script
		# directory, which is not on PATH.
		export PATH="$PATH:/usr/bin/core_perl"
		meson setup "pcsc-lite-$VER" build \
			--prefix=/usr \
			--libexecdir=lib \
			--sbindir=bin \
			--buildtype=plain \
			--wrap-mode=nodownload \
			-Db_pie=true \
			-Dlibsystemd=true \
			-Dlibudev=true \
			-Dpolkit=false \
			-Dserial=true \
			-Dsystemdunit=system
		meson compile -C build -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- The pcscd system user comes from usr/lib/sysusers.d (created by
	-- systemd's sysusers hook). Reader drivers (such as ccid) go into
	-- /usr/lib/pcsc/drivers, which exists as in Arch Linux.
	cmd(
		[[
		meson install -C build --destdir "$ROOT"
		install -d "$ROOT/usr/lib/pcsc/drivers"
	]],
		opts
	)

	local src = "pcsc-lite-" .. version
	zlicense(src .. "/COPYING")
	zlicense(src .. "/GPL-3.0.txt")
end

function test()
	-- Upstream's tests (UnitaryTests/) need a running pcscd and a card
	-- reader.
	cmd(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/pcscd" --version | grep -F "$VER"
		test -e "$ROOT/usr/lib/libpcsclite.so.1"
		test -f "$ROOT/usr/lib/systemd/system/pcscd.socket"
		pkg-config --exists --print-errors \
			--with-path="$ROOT/usr/lib/pkgconfig" libpcsclite
	]],
		opts
	)
	return true
end
