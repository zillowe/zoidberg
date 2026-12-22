local version = ZOI.VERSION or "3.15.0"
local sha512 = "5869372d4e19730e5c634490aed7379c8b5d461e9e745d7bc67495dc9e51dfe3a432ef594a9d67df1ac466ac1e91548aa432252d9263b116bdada5398a05fd97"
-- Release signing key (Martin Mareš), as listed in the kernel.org keyring.
local signing_key = "C466A56CADA981F4297D20C31F3D0761D9B65F0B"

metadata({
	name = "pciutils",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "PCI bus configuration space access library and tools (lspci, setpci)",
	website = "https://mj.ucw.cz/sw/pciutils/",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Martin Mares",
		website = "https://mj.ucw.cz/sw/pciutils/",
	},
	bins = {
		"lspci",
		"setpci",
		"update-pciids",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libpci.so.3" },
		hints = { dnf = "pciutils-libs", pacman = "pciutils" },
	},
	tags = { "c", "library", "cli", "pci", "hardware" },
	sources = {
		-- kernel.org signs the uncompressed tar.
		{
			url = {
				"https://cdn.kernel.org/pub/software/utils/pciutils/pciutils-" .. version .. ".tar.xz",
				"https://www.kernel.org/pub/software/utils/pciutils/pciutils-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/software/utils/pciutils/pciutils-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = {
				"https://cdn.kernel.org/pub/software/utils/pciutils/pciutils-" .. version .. ".tar.sign",
				"https://www.kernel.org/pub/software/utils/pciutils/pciutils-" .. version .. ".tar.sign",
				"https://mirrors.kernel.org/pub/software/utils/pciutils/pciutils-" .. version .. ".tar.sign",
			},
			sig_decompressed = true,
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/diffutils",
					"zoi:@core/gcc",
					"zoi:@core/kmod",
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
			"zoi:@core/hwdata",
			"zoi:@core/kmod",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "pciutils-$VER"

		make OPT="${CFLAGS}" ZLIB=no SHARED=yes \
			PREFIX=/usr \
			SBINDIR=/usr/bin \
			SHAREDIR=/usr/share/hwdata \
			MANDIR=/usr/share/man \
			-j"$(nproc)" all
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "pciutils-$VER" SHARED=yes \
			PREFIX=/usr \
			SBINDIR=/usr/bin \
			SHAREDIR=/usr/share/hwdata \
			MANDIR=/usr/share/man \
			DESTDIR="$ROOT" install install-lib

		# Remove bundled pci.ids as hwdata package provides it
		rm -rf "$ROOT"/usr/share/hwdata
	]],
		opts
	)

	zlicense("pciutils-" .. version .. "/COPYING")
end

function test()
	-- The build machine's PCI devices are unknown (and a container may
	-- hide them), so the staged lspci reads a register dump instead (-F):
	-- the device's numeric IDs and class, and its name from the source
	-- tree's pci.ids (the package leaves pci.ids to hwdata).
	cmd(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		L="$ROOT/usr/bin/lspci"
		"$L" --version | grep -qF "$VER"
		test -e "$ROOT/usr/lib/libpci.so.3"
		d="$(mktemp "$PWD/pci-dump.XXXXXX")"
		{
			echo '00:00.0 Host bridge: dump'
			echo '00: 86 80 10 12 00 00 00 00 00 00 00 06 00 00 00 00'
			for r in 10 20 30; do
				echo "$r: 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00"
			done
		} > "$d"
		test "$("$L" -n -F "$d")" = '00:00.0 0600: 8086:1210'
		"$L" -i "pciutils-$VER/pci.ids" -F "$d" | grep -q '^00:00.0 Host bridge: Intel Corporation'
		rm -f "$d"
	]],
		opts
	)
	return true
end
