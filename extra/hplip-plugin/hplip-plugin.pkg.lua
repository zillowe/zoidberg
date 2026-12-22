-- Version: always @main/hplip's. HPLIP only loads the plug-in of its own
-- version (it compares plugin.spec and hplip.state with its own), so update
-- this recipe together with @main/hplip.
local version = ZOI.VERSION or "3.26.10"
local sh = REQUIRE("sh")
-- Repackaged upstream binary (Zoidberg guidelines, 3.4): HP's printer,
-- scanner and fax plug-in is proprietary and published only as binaries.
--
-- HP's self-extracting plug-in archive for the release, from HP's developer
-- site (the dated directory HP put it in), pinned by the sha256 in the
-- AUR's hplip-plugin PKGBUILD. HP signs it (hplip-<version>-plugin.run.asc,
-- key 82FFA7C6AA7411D934BDE173AC69536A2CF3A243, the one the AUR checks), but
-- that key's self-signatures use SHA-1, which Zoi's verifier refuses, so
-- the pinned hash is the trust anchor. HP's server refuses curl's default
-- user agent, so prepare() downloads it with a browser's, as the AUR does.
local sha256 = "7d5478ab8acfd225ca1ad1a8852dbf4bb95422f1a302523876cbefc69ccaf774"
local upload_dir = "2026-12"
--
-- Local only (zpa = false, zsa = false): HP's plug-in licence (license.txt
-- in the archive) grants use, not redistribution, and Arch Linux keeps it
-- in the AUR. CI does not build or publish it; the installing machine
-- downloads it from HP and stages it.
--
-- Installed as the AUR package installs it: the print, scan and fax
-- plug-ins and the firmware into HPLIP's home (/usr/share/hplip, as
-- @main/hplip's /etc/hp/hplip.conf sets it), the SANE backends for the
-- scanners that need them into /usr/lib/sane, and /var/lib/hp/hplip.state
-- marking the plug-in installed with its licence accepted.

-- HP's architecture names.
local hp_arch = ({ amd64 = "x86_64", arm64 = "arm64" })[SYSTEM.ARCH] or "x86_64"
local hplip_home = "/usr/share/hplip"

metadata({
	name = "hplip-plugin",
	repo = "extra",
	version = version,
	revision = "1",
	-- HP's binaries, byte for byte.
	debug = { strip = false },
	description = "Binary plug-in for HP's HPLIP printer, scanner and fax drivers",
	website = "https://developers.hp.com/hp-linux-imaging-and-printing/binary_plugin.html",
	license = "LicenseRef-HPLIP-Plugin",
	-- Not redistributable: no prebuilt archive, no source bundle.
	zpa = false,
	zsa = false,
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "HP Inc.",
		website = "https://developers.hp.com/hp-linux-imaging-and-printing",
	},
	backup = { "${usrroot}/var/lib/hp/hplip.state" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "pre-compiled" },
	zoios = true,
	tags = { "printer", "scanner", "driver", "hp", "proprietary" },
})

dependencies({
	build = {
		types = {
			["pre-compiled"] = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/binutils",
					"zoi:@core/coreutils",
					"zoi:@core/curl",
					"zoi:@core/findutils",
					"zoi:@core/gzip",
					"zoi:@core/sed",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/hplip",
			"zoi:@main/libusb-compat",
			"zoi:@main/sane",
		},
		optional = {
			"zoi:@core/libjpeg-turbo: JPEG for some of the SANE plug-ins",
		},
	},
})

local run = "hplip-" .. version .. "-plugin.run"

function prepare()
	cmd(
		[[
		ua="Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
		curl -sSfL --retry 3 --retry-delay 3 --user-agent "$ua" \
			"https://developers.hp.com/sites/default/files/$DIR/$RUN" -o "$RUN"
		echo "$SHA256  $RUN" | sha256sum -c -
		sh "$RUN" --target plugin --noexec --nox11
	]],
		{ check = true, env = { RUN = run, DIR = upload_dir, SHA256 = sha256 } }
	)
end

function package()
	cmd(
		[[
		cd plugin
		home="$ROOT$HOME_DIR"
		sane="$ROOT/usr/lib/sane"
		install -Dm644 -t "$home/data/firmware" ./*.fw.gz
		install -Dm644 -t "$home/data/plugins" license.txt
		find . -maxdepth 1 -type f \( -name "lj-$A.so" -o -name "ij-$A.so" -o -name "hbpl1-$A.so" \) \
			-exec install -Dm755 -t "$home/prnt/plugins" {} +
		find . -maxdepth 1 -type f -name "bb_*-$A.so" -exec install -Dm755 -t "$home/scan/plugins" {} +
		find . -maxdepth 1 -type f -name "fax_*-$A.so" -exec install -Dm755 -t "$home/fax/plugins" {} +
		# HPLIP opens them without the architecture suffix.
		for so in "$home"/*/plugins/*-"$A".so; do
			ln -srf "$so" "${so%-$A.so}.so"
		done
		find . -maxdepth 1 -type f \( -name "libsane-*-$A.so*" -o -name "hpgt2500_*-$A.so" \) \
			-exec install -Dm755 -t "$sane" {} +
		for so in "$sane"/*.so*; do
			case "$so" in
			"$sane"/libsane-*-"$A".so.*)
				# libsane-<model>-<arch>.so.1.0.0: links named after the
				# soname SANE's dll backend opens (libsane-<model>.so.1).
				file="$(basename "$so")"
				soname="$(readelf -d "$so" | sed -n -E '/SONAME/ s/.*\[(.+)\]/\1/p')"
				file="${file%-$A.so.*}${soname##libsane}"
				ln -srf "$so" "$sane/$file"
				ln -srf "$sane/$file" "${so%-$A.so*}.so"
				;;
			"$sane"/*-"$A".so) ln -srf "$so" "${so%-$A.so}.so" ;;
			esac
		done
		install -Dm644 -t "$home" plugin.spec
		install -dm755 "$ROOT/var/lib/hp"
		printf '[plugin]\ninstalled = 1\neula = 1\nversion = %s\n' "$VER" > "$ROOT/var/lib/hp/hplip.state"
	]],
		{ check = true, env = { HOME_DIR = hplip_home, A = hp_arch, VER = version } }
	)
	zlicense("plugin/license.txt")
end

function test()
	-- The print plug-in HPLIP's hpcups opens, the state file HPLIP reads,
	-- and a plug-in description for this release.
	sh.run(
		[[
		home="$ROOT$HOME_DIR"
		test -e "$home/prnt/plugins/lj.so"
		test -e "$home/prnt/plugins/hbpl1.so"
		ls "$home"/data/firmware/*.fw.gz > /dev/null
		ls "$home"/scan/plugins/bb_*.so > /dev/null
		grep -qx "version = $VER" "$ROOT/var/lib/hp/hplip.state"
		grep -q "$VER" "$home/plugin.spec"
	]],
		{ HOME_DIR = hplip_home, VER = version }
	)
	return true
end
