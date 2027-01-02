-- Version: the AMF release and its build number, as AMD's packages have it.
local version = ZOI.VERSION or "26.20.618"
local sh = REQUIRE("sh")
-- Repackaged upstream binary (Zoidberg guidelines, 3.4): AMD's Advanced
-- Media Framework runtime is proprietary and published only as binaries
-- (Ubuntu packages in AMD's apt repository); there is no source to build.
--
-- AMD's two Ubuntu 24.04 packages from its AMF repository (the one its AMF
-- installer sets up): the AMF runtime (libamfrt64) and the encoder core it
-- drives (libamdenc64). prepare() checks the packages against AMD's apt
-- index: the repository's Release file, signed by AMD's "AMF Signing
-- Service" key (the one AMD's installer, a release asset of AMF on GitHub,
-- tells apt to trust), lists the sha256 of the Packages index, which lists
-- the sha256 of each package.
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
local repo = "https://repo.radeon.com/amf/" .. string.match(version, "^(%d+%.%d+)") .. "/ubuntu"
local codename = "noble"
local debs = {
	{
		file = "amf-amdgpu-pro_" .. version .. "-1_amd64.deb",
		sha256 = "3f5e06377fdc95b5f7355d0880482e256c394c23ac99c9513169bc37ced8a0b0",
	},
	{
		file = "libamdenc-amdgpu-pro_" .. version .. "-1_amd64.deb",
		sha256 = "ed511bab5244e89e6b41c03eda8bd9c5ecb288c9258e9d9bab9d6098b98496d0",
	},
}
-- AMD's signing key for the repository.
local signing_key = "4EFCA9C809E3CC7E7CA21A5E2DEF88C607F8EBCD"
-- The repository's index for Ubuntu 24.04: the signed Release, its
-- signature, and the amd64 Packages index it lists.
local release_sha256 = "e9bfcda6b0d112d51d33dc020a96b11a4d956d1d0eeea4df223b094edcfecf66"
local release_sig_sha256 = "755c37c53285326d8778bc5dbe3dcdff6ff221e21780289dcdb4f70d2a9ff47f"
local packages_sha256 = "48c5044f68d349b978e0937d9341d47f54a8b8fd531edac6972a7731066b3687"

local dist = repo .. "/dists/" .. codename
local sources = {
	{ url = dist .. "/Release", sha256 = release_sha256 },
	{ url = dist .. "/Release.gpg", sha256 = release_sig_sha256, extract = false },
	{ url = dist .. "/main/binary-amd64/Packages", sha256 = packages_sha256 },
}
for _, deb in ipairs(debs) do
	table.insert(sources, { url = repo .. "/pool/main/" .. codename .. "/" .. deb.file, sha256 = deb.sha256, extract = false })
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
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature("Release", "Release.gpg", key) then
		error("bad AMD signature on the repository's Release")
	end
	local checks = {}
	for _, deb in ipairs(debs) do
		table.insert(checks, deb.file)
	end
	cmd(
		[[
		# The signed Release lists the Packages index's sha256 ...
		grep -q "^ $PACKAGES_SHA256 [ 0-9]* main/binary-amd64/Packages\$" Release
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
