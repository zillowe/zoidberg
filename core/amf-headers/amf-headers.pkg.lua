local version = ZOI.VERSION or "1.5.3"
local sh = REQUIRE("sh")
-- AMD's header bundle for the release (AMF-headers-v<version>.tar.gz, made
-- by the repository's publish-header workflow from amf/public/include),
-- pinned by the sha256 GitHub publishes for that release asset. Arch Linux
-- and Gentoo build the tag's full repository archive instead (hundreds of
-- megabytes of samples and prebuilt binaries); nobody publishes a sha512
-- for the bundle, and upstream signs nothing.
local sha256 = "0f521ad98041f8001147cded4a660127f18b1c27a801a5cd691bda1fa48381be"

-- The AMD Advanced Media Framework API headers, as Arch Linux installs them
-- (/usr/include/AMF). Header-only and MIT: core/ffmpeg builds its AMF
-- encoders and filters against them and loads AMD's runtime
-- (libamfrt64.so.1, the proprietary @extra/amf-amdgpu-pro) at run time,
-- only when it is installed. The bundle has no licence file: files/LICENSE.txt
-- is upstream's LICENSE.txt from the same tag (AMD's standards notice and
-- the MIT licence the headers carry).

metadata({
	name = "amf-headers",
	repo = "core",
	version = version,
	revision = "1",
	description = "Header files for AMD Advanced Media Framework",
	website = "https://github.com/GPUOpen-LibrariesAndSDKs/AMF",
	git = "https://github.com/GPUOpen-LibrariesAndSDKs/AMF",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Advanced Micro Devices, Inc.",
		website = "https://gpuopen.com/advanced-media-framework/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { pacman = "amf-headers" },
	},
	tags = { "c++", "headers", "video", "gpu", "amd" },
	sources = {
		{
			url = "https://github.com/GPUOpen-LibrariesAndSDKs/AMF/releases/download/v"
				.. version
				.. "/AMF-headers-v"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/coreutils",
				},
			},
		},
	},
	test = {
		required = {
			-- the compile check
			"zoi:@core/gcc",
		},
	},
})

local src = "amf-headers-v" .. version

function package()
	sh.run(
		[[
		install -dm755 "$ROOT/usr/include"
		cp -dr --no-preserve=ownership "$SRC/AMF" "$ROOT/usr/include/AMF"
	]],
		{ SRC = src }
	)
	zlicense("${pkgluadir}/files/LICENSE.txt", "LICENSE.txt")
end

function test()
	-- The headers are the release's (Version.h) and a C++ program that
	-- uses the factory interface compiles against them.
	sh.run(
		[[
		inc="$ROOT/usr/include"
		v="$(awk '/#define AMF_VERSION_(MAJOR|MINOR|RELEASE) /{printf "%s%s", s, $3; s="."}' "$inc/AMF/core/Version.h")"
		test "$v" = "$VER"
		test -f "$inc/AMF/components/VideoEncoderVCE.h"
		printf '%s\n' '#include <AMF/core/Factory.h>' 'int main() { return AMF_FULL_VERSION ? 0 : 1; }' > amf-test.cpp
		g++ -fsyntax-only -I"$inc" amf-test.cpp
		rm amf-test.cpp
	]],
		{ VER = version }
	)
	return true
end
