local version = ZOI.VERSION or "3.1.1"
local sh = REQUIRE("sh")
-- Upstream publishes the driver as two files, which its packages (the AUR's
-- among them) use too: nouveau as it is in Linux 6.18.34 to 6.18.38, each of
-- its 1302 files compared with those releases when it was pinned, and the
-- project's changes. The sha256 are those in the AUR's PKGBUILD. Upstream
-- signs nothing, and its archive of the tag also has a graphics card's
-- firmware and parts of NVIDIA's driver in it, which are not needed.
local source_sha256 = "1426cea7f5c4959cfcaec78b4974cde3071f51eb9fdf9beedf38efae0bc6b9ad"
local source_sha512 =
	"bcfa0bfe30ec71e097ed99c687f8d8a11fbd4c2bb14d92321c44fce0a202ea4fdccec15d0f691f4bc5ae4bd809033a873685431c784bd47c19e76a0aa0c87a7c"
local patch_sha256 = "c748edafde6b4487894fbd0aa4caae9748f1a121cf8dad8e4e746a34d0a64464"
local patch_sha512 =
	"6299e495256c72edbe12193acce79a08efd3857d46dddc0a288921c25fe6f2a7556bb81ad9b31d68517d8adfdf2e8e7dbfd9b689e81e5edccc70e1dce7c932a5"
local license_sha512 =
	"203d290578f6cb4a042cc5c079d7cadcd091cd959f18e08ec222f4c04c4c2f0b28f4712b98fabc437da7a669c13a8711913bea70bb23d48878ae4152ac69a493"
-- The release that has nouveau-source.tar.gz; later ones only change the patch.
local source_tag = "v2.1.0"
local raw = "https://raw.githubusercontent.com/Twilight0/nouveau-dkms/v" .. version .. "/"

-- nouveau-dkms: nouveau with clock control for NVIDIA's Fermi cards (GF100 to
-- GF119), built by DKMS (@main/dkms) for each installed kernel. Experimental,
-- by one developer and a few contributors. Unlike upstream's packages:
-- - no modules-load.d file: udev loads nouveau for the cards that need it;
-- - no modprobe.d file: memory reclocking stays off, as upstream has it, and
--   so does vblank_continuous, which upstream's file turns on for its
--   author's 120 Hz laptop;
-- - dkms.conf names the kernels upstream supports;
-- - nouveau-clocks.service, which sets a performance state at boot. It is
--   not enabled, and does nothing until a card and a state are configured.
-- Secure Boot, the hardening options and the risks: files/README.

metadata({
	name = "nouveau",
	repo = "extra/dkms",
	version = version,
	revision = "1",
	description = "nouveau with clock control for old (Fermi) NVIDIA cards, experimental (DKMS)",
	website = "https://github.com/Twilight0/nouveau-dkms",
	git = "https://github.com/Twilight0/nouveau-dkms",
	-- nouveau's own files are MIT; the project's changes GPL-2.0-only.
	license = "GPL-2.0-only AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Twilight0 and the nouveau developers",
		website = "https://github.com/Twilight0/nouveau-dkms",
	},
	backup = { "${usrroot}/etc/nouveau-clocks.conf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { pacman = "nouveau-dkms" },
	},
	tags = { "c", "kernel", "modules", "drivers", "nvidia", "dkms" },
	sources = {
		{
			url = "https://github.com/Twilight0/nouveau-dkms/releases/download/" .. source_tag .. "/nouveau-source.tar.gz",
			sha256 = source_sha256,
			sha512 = source_sha512,
		},
		{
			url = raw .. "nouveau.patch",
			sha256 = patch_sha256,
			sha512 = patch_sha512,
		},
		{
			url = raw .. "LICENSE",
			sha512 = license_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/coreutils",
					"zoi:@core/patch",
					"zoi:@core/sed",
				},
			},
		},
	},
	-- test() builds the module, as DKMS will on the user's machine.
	test = {
		required = {
			"zoi:@core/linux:headers",
			"zoi:@main/dkms",
		},
	},
	runtime = {
		required = {
			"zoi:@core/coreutils",
			"zoi:@core/grep",
			"zoi:@core/linux:headers",
			"zoi:@main/dkms",
		},
		optional = {
			"zoi:@core/linux/hardened:headers: to build it for the hardened kernel",
		},
	},
})

service({
	units = {
		systemd = { "nouveau-clocks.service" },
	},
})

function prepare()
	sh.run([[
		patch -Np1 -F0 -d nouveau-source -i ../nouveau.patch
	]])
end

function package()
	sh.run(
		[[
		D="$ROOT/usr/src/nouveau-dkms-$VER"
		mkdir -p "$D"
		cp -r nouveau-source/. "$D"
		sed "s/@VERSION@/$VER/" "$PKGLUADIR/files/dkms.conf" > "$D/dkms.conf"
		find "$ROOT/usr/src" -type d -exec chmod 755 {} +
		find "$ROOT/usr/src" -type f -exec chmod 644 {} +
		install -Dm755 "$PKGLUADIR/files/set-clocks" -t "$ROOT/usr/lib/nouveau-dkms"
		install -Dm644 "$PKGLUADIR/files/nouveau-clocks.service" -t "$ROOT/usr/lib/systemd/system"
		install -Dm644 "$PKGLUADIR/files/nouveau-clocks.conf" -t "$ROOT/etc"
		install -Dm644 "$PKGLUADIR/files/README" -t "$ROOT/usr/share/doc/nouveau-dkms"
	]],
		{ VER = version }
	)
	zlicense("LICENSE")
end

function test()
	sh.run(
		[[
		S="$ROOT/usr/src/nouveau-dkms-$VER"
		# Nothing turns memory reclocking on, and the driver has it off.
		grep -A1 '"NvFermiMemReclock"' "$S/nvkm/subdev/clk/base.c" | grep -q false
		if grep -rqsE '^[^#]*(NvFermi|options)' "$ROOT/etc" "$ROOT/usr/lib/modprobe.d"; then
			exit 1
		fi

		# The clock script, on a made-up /sys: it changes the card it was
		# told to, and nothing with another card, driver or state.
		w="$(mktemp -d "$PWD/nouveau-test.XXXXXX")"
		dev="$w/sys/bus/pci/drivers/nouveau/0000:01:00.0"
		dri="$w/sys/kernel/debug/dri/0000:01:00.0"
		mkdir -p "$dev" "$dri" "$w/sys/module/nouveau"
		echo 0x10de > "$dev/vendor"
		echo 0x0f02 > "$dev/device"
		states='03: core 50 MHz
0f: core 700 MHz
AC: core 405 MHz'
		clocks() {
			echo "$1" > "$w/sys/module/nouveau/taint"
			echo "$states" > "$dri/pstate"
			SYSFS="$w/sys" DELAY=0 CARD="$2" STATE="$3" sh "$ROOT/usr/lib/nouveau-dkms/set-clocks" > "$w/log" 2>&1
		}
		clocks OE 10de:0f02 0f
		test "$(cat "$dri/pstate")" = 0f
		for args in "OE 10de:1b80 0f" "E 10de:0f02 0f" "OE '' 0f" "OE 10de:0f02 ''"; do
			eval "clocks $args"
			test "$(cat "$dri/pstate")" = "$states"
		done
		if clocks OE 10de:0f02 0a; then exit 1; fi
		test "$(cat "$dri/pstate")" = "$states"

		# DKMS builds the module, in directories of its own.
		for build in "${KERNELS:-/usr/lib/modules}"/*/build; do kdir="$build"; done
		kver="$(cat "$kdir/version" 2>/dev/null || basename "$(dirname "$kdir")")"
		mkdir -p "$w/tree" "$w/modules"
		d() { dkms "$@" --dkmstree "$w/tree" --sourcetree "$ROOT/usr/src" --installtree "$w/modules"; }
		d add "nouveau-dkms/$VER"
		d build "nouveau-dkms/$VER" -k "$kver" --kernelsourcedir "$kdir" > "$w/build.log" 2>&1 ||
			{ cat "$w/build.log"; tail -n 60 "$w/tree/nouveau-dkms/$VER/build/make.log"; exit 1; }
		ko="$(find "$w/tree/nouveau-dkms/$VER/$kver" -name 'nouveau.ko*')"
		modinfo -F vermagic "$ko" | grep -qF "$kver "
		modinfo -F parm "$ko" | grep -q '^vblank_continuous:'
		modinfo -F alias "$ko" | grep -q '^pci:v000010DE'
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
