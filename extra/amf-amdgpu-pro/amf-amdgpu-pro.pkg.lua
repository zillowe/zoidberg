-- Version: the AMDGPU-PRO release and its build number (AUR's
-- 25.10_2202160, with a dot: Zoi keeps "_" for the epoch). The AMF runtime
-- inside is AMF 1.4.37.
local version = ZOI.VERSION or "25.10.2202160"
local major, build = string.match(version, "^(%d+%.%d+)%.(%d+)$")
major = major or "25.10"
build = build or "2202160"
local sh = REQUIRE("sh")
-- Repackaged upstream binary (Zoidberg guidelines, 3.4): AMD's Advanced
-- Media Framework runtime is proprietary and published only as binaries
-- (Ubuntu packages in AMD's apt repository); there is no source to build.
--
-- AMD's two Ubuntu 22.04 packages from the AMDGPU 6.4.4 repository, as the
-- AUR's amdgpu-pro-installer (amf-amdgpu-pro) repackages them: the AMF
-- runtime (libamfrt64) and the encoder core it drives (libamdenc64). Their
-- sha256 values are the AUR PKGBUILD's, and prepare() also checks them
-- against AMD's apt index: the repository's InRelease, clear-signed by AMD's
-- repository key (the one AMD's ROCm and AMDGPU installation guides tell apt
-- to trust, served at repo.radeon.com/rocm/rocm.gpg.key), lists the sha256
-- of the Packages index, which lists the sha256 of each package.
--
-- Local only (zpa = false, zsa = false): AMD's AMDGPU-PRO end user licence
-- (the packages' copyright file) does not grant redistribution, no
-- distribution ships it in its official repositories, and nixpkgs classes
-- it unfree (not redistributable). CI does not build or publish it; it is
-- built on the installing machine from AMD's own download.
--
-- @core/ffmpeg (its AMF encoders, built with @core/amf-headers) loads
-- libamfrt64.so.1 when an AMF encoder is opened; AMF encodes through
-- Vulkan, with Mesa's RADV (@main/mesa) as the AUR package uses it.
local repo = "https://repo.radeon.com/amdgpu/6.4.4/ubuntu"
local ubuntu = "22.04"
local amf_ver = "1.4.37"
local debs = {
	{
		file = "amf-amdgpu-pro_" .. amf_ver .. "-" .. build .. "." .. ubuntu .. "_amd64.deb",
		path = "/pool/proprietary/a/amf-amdgpu-pro/",
		sha256 = "aca18c5f111010994e71725c0b548ee18657570bb5663fbac6afaae8e4abda90",
	},
	{
		file = "libamdenc-amdgpu-pro_" .. major .. "-" .. build .. "." .. ubuntu .. "_amd64.deb",
		path = "/pool/proprietary/liba/libamdenc-amdgpu-pro/",
		sha256 = "ddbf38c9158fae3ec46b05bdce74f09daa406f1ce620da7fd0cb4e96bf664c95",
	},
}
-- AMD's signing key for the repository.
local signing_key = "CA8BB4727A47B4D09B4EE8969386B48A1A693C5C"
-- The jammy InRelease (dated 2025-09-18), pinned when this recipe was
-- written, and the sha256 of the proprietary amd64 Packages index it lists.
local inrelease_sha512 =
	"4aa0e32875113f6ae367e9ab851925492f1b19958f2ada2b0385b06e427dbabd8ba5555cfcbbdb3cf9e8df418c649315b0dd5ede22488bf823067897d1ed1776"
local packages_sha256 = "2b8646a6d8ccda8a77b901a4b6278d4b7ce5f1d8ff178efb260c1e7249967d79"

local sources = {
	{ url = repo .. "/dists/jammy/InRelease", sha512 = inrelease_sha512 },
	{ url = repo .. "/dists/jammy/proprietary/binary-amd64/Packages", sha256 = packages_sha256 },
}
for _, deb in ipairs(debs) do
	table.insert(sources, { url = repo .. deb.path .. deb.file, sha256 = deb.sha256, extract = false })
end

metadata({
	name = "amf-amdgpu-pro",
	repo = "extra",
	version = version,
	revision = "1",
	-- AMD's binaries, byte for byte.
	debug = { strip = false },
	description = "AMD Advanced Media Framework runtime (AMDGPU-PRO hardware video encoding)",
	website = "https://github.com/GPUOpen-LibrariesAndSDKs/AMF/wiki/Driver%20Linux",
	license = "LicenseRef-AMDGPU-PRO-EULA",
	-- Not redistributable: no prebuilt archive, no source bundle.
	zpa = false,
	zsa = false,
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Advanced Micro Devices, Inc.",
		website = "https://www.amd.com/",
	},
	provides = { "libamfrt64.so", "libamdenc64.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "pre-compiled" },
	zoios = true,
	tags = { "video", "encoder", "gpu", "amd", "proprietary", "hardware-acceleration" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			["pre-compiled"] = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/coreutils",
					"zoi:@core/gawk",
					"zoi:@core/grep",
					"zoi:@core/sed",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libdrm",
			"zoi:@core/vulkan-icd-loader",
		},
		optional = {
			"zoi:@main/mesa: RADV, the Vulkan driver AMF encodes through",
		},
	},
})

function prepare()
	cmd(
		[[
		# InRelease is clear-signed: split it into the signed text (without
		# the final newline, which is not signed) and a detached signature.
		awk 'f == 0 && /^$/ { f = 1; next } /^-----BEGIN PGP SIGNATURE-----$/ { exit } f == 1' \
			InRelease | sed 's/^- //' | head -c -1 > Release
		sed -n '/^-----BEGIN PGP SIGNATURE-----$/,/^-----END PGP SIGNATURE-----$/p' \
			InRelease > Release.sig
	]],
		{ check = true }
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature("Release", "Release.sig", key) then
		error("bad AMD signature on the repository's InRelease")
	end
	local checks = {}
	for _, deb in ipairs(debs) do
		table.insert(checks, deb.file)
	end
	cmd(
		[[
		# The signed Release lists the Packages index's sha256 ...
		grep -q "^ $PACKAGES_SHA256 [0-9]* proprietary/binary-amd64/Packages\$" Release
		# ... and Packages lists each package's.
		for deb in $DEBS; do
			sum="$(awk -v f="$deb" '$1 == "Filename:" { m = ($2 ~ ("/" f "$")) } m && $1 == "SHA256:" { print $2; exit }' Packages)"
			test -n "$sum"
			echo "$sum  $deb" | sha256sum -c -
		done
		mkdir -p debroot
		for deb in $DEBS; do
			rm -rf debx && mkdir debx
			(cd debx && ar x "../$deb" && tar -C ../debroot -xf data.tar.*)
		done
		rm -rf debx
	]],
		{ check = true, env = { PACKAGES_SHA256 = packages_sha256, DEBS = table.concat(checks, " ") } }
	)
end

function package()
	-- As the AUR package: the libraries from /opt/amdgpu-pro to /usr/lib,
	-- and the packages' copyright files (the EULA) as the licence.
	cmd(
		[[
		install -dm755 "$ROOT/usr/lib"
		cp -a debroot/opt/amdgpu-pro/lib/x86_64-linux-gnu/. "$ROOT/usr/lib/"
		mkdir -p lic
		for pkg in amf-amdgpu-pro libamdenc-amdgpu-pro; do
			cp "debroot/usr/share/doc/$pkg/copyright" "lic/copyright.$pkg"
		done
	]],
		{ check = true }
	)
	zlicense("lic/copyright.amf-amdgpu-pro", "copyright.amf-amdgpu-pro")
	zlicense("lic/copyright.libamdenc-amdgpu-pro", "copyright.libamdenc-amdgpu-pro")
end

function test()
	-- The runtime FFmpeg loads, with AMF's entry points, and the encoder
	-- core, both resolving their libraries (apart from each other).
	sh.run([[
		rt="$ROOT/usr/lib/libamfrt64.so.1"
		test -e "$rt"
		nm -D --defined-only "$rt" | grep -q ' AMFInit$'
		nm -D --defined-only "$rt" | grep -q ' AMFQueryVersion$'
		ls "$ROOT"/usr/lib/libamdenc64.so* > /dev/null
		test ! -e "$ROOT/opt"
	]])
	return true
end
