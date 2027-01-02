local version = ZOI.VERSION or "2.5.6"
-- The release tarball (Arch Linux builds the signed git tag). No
-- distribution publishes a sha512 for 2.5.5 yet (Gentoo and Alpine are at
-- older releases), so this one was computed from the download, whose
-- upstream signature was checked against the key below.
local sha512 = "66fc2a5ce4297bbe269fb01f673be29a47de17a04e3613c1c214b45d0cb680504777855e02901b212fe771709b7a04bf23f9e815ffc45b4a1f4b0532f7fa9f01"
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
	sources = {
		{
			url = "https://pcsclite.apdu.fr/files/pcsc-lite-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					-- pod2man, for the pcsc-spy man page.
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			-- libglib, libgobject (pcscd, through libpolkit-gobject)
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			-- pcscd asks polkitd whether a client may use the readers.
			"zoi:@core/polkit",
			"zoi:@core/systemd:libs",
		},
		optional = {
			"zoi:@core/python:for pcsc-spy, the API call trace logger",
		},
	},
})

service({
	units = {
		systemd = { "pcscd.socket", "pcscd.service" },
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- Arch Linux's options, polkit included: pcscd asks polkitd before a
	-- client may use a reader, and upstream's policy (installed into
	-- polkit's actions directory) lets users of the active local session
	-- through, as on Arch. Other users (SSH sessions, system services) need
	-- a polkit rule.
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
			-Dpolkit=true \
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
		"$ROOT/usr/bin/pcscd" --version | grep -qw polkit
		readelf -d "$ROOT/usr/bin/pcscd" | grep -F 'libpolkit-gobject-1.so'
		test -f "$ROOT/usr/share/polkit-1/actions/org.debian.pcsc-lite.policy"
		test -e "$ROOT/usr/lib/libpcsclite.so.1"
		test -f "$ROOT/usr/lib/systemd/system/pcscd.socket"
		pkg-config --exists --print-errors \
			--with-path="$ROOT/usr/lib/pkgconfig" libpcsclite
	]],
		opts
	)
	return true
end
