local version = ZOI.VERSION or "1.721.2"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.620.2 tag, pinned by hash; it matches Gentoo's
-- Manifest (SHA512). Upstream publishes no signature. Arch Linux builds a
-- newer tag (1.721.2) from git, for which no tarball hash is published;
-- Mesa 26.3 needs 1.619.1 or later (Gentoo's dependency).
local sha512 =
	"a802e548b0e5a332ac42e843020d16f6797bd5e85945d10115f9017ef85f1fedbadcb2b07437320eab3924970e7ea72792e43a8aa020545b31e5ea38556163be"

-- As Arch Linux: the Direct3D 12 headers and the DirectX-Guids and
-- d3dx12-format-properties static libraries, for @main/mesa's d3d12
-- Gallium and dzn Vulkan drivers (Direct3D 12 under WSL), without
-- upstream's tests.

metadata({
	name = "directx-headers",
	repo = "main",
	version = version,
	revision = "1",
	description = "DirectX headers for using D3D12",
	website = "https://github.com/microsoft/DirectX-Headers",
	git = "https://github.com/microsoft/DirectX-Headers",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Microsoft Corporation",
		website = "https://github.com/microsoft/DirectX-Headers",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "directx-headers-devel", pacman = "directx-headers", apt = "directx-headers-dev" },
	},
	tags = { "c++", "headers", "directx", "d3d12", "graphics" },
	sources = {
		{
			url = "https://github.com/microsoft/DirectX-Headers/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "directx-headers-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
})

local src = "DirectX-Headers-" .. version

function build()
	meson.setup(src, "build", { "-Dbuild-test=false" })
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- A C++ program compiles against the staged headers and links the GUID
	-- library through pkg-config.
	sh.run(
		[[
		w="$(mktemp -d "$PWD/directx-headers-test.XXXXXX")"
		cat > "$w/t.cpp" <<'EOF'
#include <wsl/winadapter.h>
#include <directx/d3d12.h>
#include <dxguids/dxguids.h>
int main() { return IID_ID3D12Device.Data1 == 0x189819f1 ? 0 : 1; }
EOF
		export PKG_CONFIG_PATH="$ROOT/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$ROOT"
		test "$(pkg-config --modversion DirectX-Headers)" = "$VER"
		c++ "$w/t.cpp" -o "$w/t" $(pkg-config --cflags --libs DirectX-Headers)
		"$w/t"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
