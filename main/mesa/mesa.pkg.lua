local version = ZOI.VERSION or "26.3.3"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Mesa's release tarball, pinned by Alpine Linux's sha512sums (Arch Linux
-- pins the same file by sha256, 36d5dd6f...), and checked against its
-- signature.
local sha512 =
	"cdf57f90f9bec7e9d6480cbce6f449652916c48ff5279cea79ebda1c0e373f5e83044c73fe54555ef36e4a5bfa37ba8864b91726e10d3005a30003c7b6b7760d"
-- Mesa's release managers, as listed by Arch Linux; the committed keys are
-- keys.openpgp.org's copies. Arch also lists Andres Gomez
-- (946D09B5E4C9845E63075FF1D961C596A7203456) and Juan A. Suarez Romero
-- (A5CC9FEC93F2F837CB044912336909B6B25FADFA,
-- E3E8F480C52ADD73B278EE78E1ECBE07D7D70895), whose keys keys.openpgp.org
-- does not serve, and Emil Velikov
-- (8703B6700E7EE06D7A39B8D6EDAE37B02CEB490D), whose key is bound only with
-- SHA-1 self-signatures that Zoi's verifier rejects; a release one of them
-- signs needs its hash pinned without the signature check.
local signing_keys = {
	"71C4B75620BC75708B4BDB254C95FAAB3EB073EC", -- Dylan Baker
	"57551DE15B968F6341C248F68D8E31AFC32428A6", -- Eric Engestrom
}
local revision = "1"
-- The Venus protocol generator, which Mesa wants in exactly the version its
-- subprojects/venus-protocol.wrap names. Arch Linux packages it; as only
-- Mesa's build uses it (it makes headers for the virtio Vulkan driver), it is
-- built here as the Meson subproject upstream ships the wrap for. GitLab's
-- archive of the tag, for which nobody publishes a hash or a signature.
local venus = "1.1.3"
local venus_sha512 =
	"dadf257667b363292d7dbaa0fda47bb8e0a2347f8e419845ed98119d4a50977b46ba88d50cb5d3a154c310cbd206d1e40ae2fae30faddea226313c75271a6540"
local x86 = SYSTEM.ARCH == "amd64"

-- The Rust crates NVK (and Rusticl) build as Meson subprojects, the
-- versions the release's subprojects/*-rs.wrap files name (Arch Linux's
-- list for the same release). Each is the crates.io download, pinned by the sha256
-- crates.io's index publishes for it (the same digests as Arch Linux's
-- sha256sums), saved as Meson's package cache expects it.
local crates = {
	{ "bitflags", "2.9.1", "1b8e56985ec62d17e9c1001dc89c88ecd7dc08e47eba5ec7c29c7b5eeecde967" },
	{ "cfg-if", "1.0.0", "baf1de4339761588bc0619e3cbc0120ee582ebb74b53b4efbf79117bd2da40fd" },
	{ "equivalent", "1.0.1", "5443807d6dff69373d433ab9ef5378ad8df50ca6298caf15de6e52e24aaf54d5" },
	{ "errno", "0.3.12", "cea14ef9355e3beab063703aa9dab15afd25f0667c341310c1e5274bb1d0da18" },
	{ "hashbrown", "0.14.1", "7dfda62a12f55daeae5015f81b0baea145391cb4520f86c248fc615d72640d12" },
	{ "indexmap", "2.2.6", "168fb715dda47215e360912c096649d23d58bf392ac62f73919e831745e40f26" },
	{ "libc", "0.2.185", "52ff2c0fe9bc6cb6b14a0592c2ff4fa9ceb83eea9db979b0487cd054946a2b8f" },
	{ "log", "0.4.27", "13dc2df351e3202783a1fe0d44375f7295ffb4049267b0f3018346dc122a1d94" },
	{ "mach2", "0.7.0", "b0d28e293f2b8c9d2b2d1c0193bd3c1cbdc0d2cf396888dc01162f7cf9d6c3f3" },
	{ "once_cell", "1.8.0", "692fcb63b64b1758029e0a96ee63e049ce8c5948587f2f7208df04625e5f6b56" },
	{ "paste", "1.0.14", "de3145af08024dea9fa9914f381a17b8fc6034dfb00f3a84013f7ff43f29ed4c" },
	{ "pest", "2.8.0", "198db74531d58c70a361c42201efde7e2591e976d518caf7662a47dc5720e7b6" },
	{ "pest_derive", "2.8.0", "d725d9cfd79e87dccc9341a2ef39d1b6f6353d68c4b33c177febbe1a402c97c5" },
	{ "pest_generator", "2.8.0", "db7d01726be8ab66ab32f9df467ae8b1148906685bbe75c82d1e65d7f5b3f841" },
	{ "pest_meta", "2.8.0", "7f9f832470494906d1fca5329f8ab5791cc60beb230c74815dff541cbd2b5ca0" },
	{ "proc-macro2", "1.0.86", "5e719e8df665df0d1c8fbfd238015744736151d4445ec0836b8e628aae103b77" },
	{ "quote", "1.0.35", "291ec9ab5efd934aaf503a6466c5d5251535d108ee747472c3977cc5acc868ef" },
	{ "remain", "0.2.12", "1ad5e011230cad274d0532460c5ab69828ea47ae75681b42a841663efffaf794" },
	{ "roxmltree", "0.20.0", "6c20b6793b5c2fa6553b250154b78d6d0db37e72700ae35fad9387a46f487c97" },
	{ "rustc-hash", "2.1.1", "357703d41365b4b27c590e3ed91eabb1b663f07c4c084095e60cbed4362dff0d" },
	{ "rustix", "1.1.4", "b6fe4565b9518b83ef4f91bb47ce29620ca828bd32cb7e408f0062e9930ba190" },
	{ "syn", "2.0.87", "25aa4ce346d03a6dcd68dd8b4010bcb74e54e62c90c573f394c46eae99aba32d" },
	{ "thiserror", "2.0.11", "d452f284b73e6d76dd36758a0c8684b1d5be31f92b89d07fd5822175732206fc" },
	{ "thiserror-impl", "2.0.11", "26afc1baea8a989337eeb52b6e72a039780ce45c3edfcc9c5b9d112feeb173c2" },
	{ "ucd-trie", "0.1.6", "ed646292ffc8188ef8ea4d1e0e0150fb15a5c2e12ad9b8fc191ae7a8a7f3c4b9" },
	{ "unicode-ident", "1.0.12", "3354b9ac3fae1ff6755cb6db53683adb661634f67557942dea4facebec0fee4b" },
	{ "windows-link", "0.2.0", "45e46c0661abb7180e7b9c281db115305d49ca1709ab8242adf09666d2173c65" },
	{ "windows-sys", "0.61.1", "6f109e41dd4a3c848907eb83d5a42ea98b3769495597450cf6d153507b166f0f" },
	{ "xml", "1.2.1", "b8aa498d22c9bbaf482329839bc5620c46be275a19a812e9a22a2b07529a642a" },
	{ "zerocopy", "0.8.13", "67914ab451f3bfd2e69e5e9d2ef3858484e7074d63f204fd166ec391b54de21d" },
	{ "zerocopy-derive", "0.8.13", "7988d73a4303ca289df03316bc490e934accf371af6bc745393cf3c2c5c4f25d" },
}

-- Mesa, built as Arch Linux builds it and split as Arch Linux splits it:
-- every Gallium driver (radeonsi, r300, r600, iris, crocus, i915, nouveau,
-- virgl, svga, zink, llvmpipe, softpipe, d3d12 and the ARM SoC drivers) with
-- OpenGL through @main/libglvnd (GLX and EGL), GLES, GBM, the X11 and
-- Wayland platforms, VA-API with every video codec (video-codecs=all, as
-- Arch Linux), the Gallium HUD's sensors (lm_sensors), Valgrind
-- annotations, LLVM from @core/llvm (shared), Rusticl (OpenCL) and the
-- Vulkan drivers and layers. Mesa's version string carries the Zoidberg
-- revision (as Arch Linux adds its release), so Chromium and other GPU
-- shader caches are invalidated on rebuilds.
--
-- Sub-packages (main is Arch's mesa):
--   main:                        OpenGL, EGL, GBM and VA-API drivers
--   opencl:                      Rusticl (Arch's opencl-mesa)
--   vulkan-radeon, vulkan-intel (anv and hasvk, amd64), vulkan-nouveau
--   (NVK), vulkan-swrast (lavapipe), vulkan-virtio (Venus), vulkan-dzn
--   (Direct3D 12), vulkan-gfxstream; on arm64 also vulkan-asahi,
--   vulkan-broadcom, vulkan-freedreno, vulkan-panfrost and vulkan-powervr:
--                                the Vulkan drivers, as Arch Linux's
--   vulkan-mesa-implicit-layers: the device-select layer every driver loads
--   vulkan-mesa-layers:          the overlay, screenshot, VRAM-limit (and on
--                                amd64 Intel null-hardware) layers
--   docs:                        the HTML documentation (Sphinx, with
--                                Hawkmoth and Graphviz; Arch's mesa-docs)
-- Differences from Arch Linux:
--   * panfrost-virtio is off: Arch Linux carries a patch for it
--     (0001-panfrost-Fix-types-of-panfrost_vdrm-functions.patch) that only
--     its repository publishes.
--   * The x86-only features (Intel ray tracing, Intel's virtio-GPU native
--     context, the Intel Vulkan drivers and null-hardware layer) are built
--     on amd64 only; on arm64 the ARM Vulkan drivers get their own
--     sub-packages, as Arch Linux ARM.
--   * Rusticl's default-enabled drivers are Arch Linux's (asahi, freedreno,
--     panfrost, radeonsi); the others (llvmpipe, iris, nouveau, zink) are
--     enabled with RUSTICL_ENABLE.

local arm_vulkan = {
	["vulkan-asahi"] = { "usr/lib/libvulkan_asahi.so", "usr/share/vulkan/icd.d/asahi_icd.json" },
	["vulkan-broadcom"] = { "usr/lib/libvulkan_broadcom.so", "usr/share/vulkan/icd.d/broadcom_icd.json" },
	["vulkan-freedreno"] = { "usr/lib/libvulkan_freedreno.so", "usr/share/vulkan/icd.d/freedreno_icd.json" },
	["vulkan-panfrost"] = { "usr/lib/libvulkan_panfrost.so", "usr/share/vulkan/icd.d/panfrost_icd.json" },
	["vulkan-powervr"] = {
		"usr/lib/libvulkan_powervr_mesa.so",
		"usr/share/vulkan/icd.d/powervr_mesa_icd.json",
	},
}

-- The files of each sub-package but main, which keeps the rest. A path
-- starting with "?" is optional (not built by every configuration).
local split = {
	opencl = { "usr/lib/libRusticlOpenCL.so*", "etc/OpenCL/vendors/rusticl.icd" },
	["vulkan-radeon"] = {
		"usr/lib/libvulkan_radeon.so",
		"usr/share/drirc.d/*-radv-*.conf",
		"usr/share/vulkan/icd.d/radeon_icd.json",
	},
	["vulkan-nouveau"] = { "usr/lib/libvulkan_nouveau.so", "usr/share/vulkan/icd.d/nouveau_icd.json" },
	["vulkan-swrast"] = { "usr/lib/libvulkan_lvp.so", "usr/share/vulkan/icd.d/lvp_icd.json" },
	["vulkan-virtio"] = { "usr/lib/libvulkan_virtio.so", "usr/share/vulkan/icd.d/virtio_icd.json" },
	["vulkan-dzn"] = {
		"usr/lib/libvulkan_dzn.so",
		"?usr/lib/libspirv_to_dxil.*",
		"?usr/bin/spirv2dxil",
		"usr/share/vulkan/icd.d/dzn_icd.json",
	},
	["vulkan-gfxstream"] = {
		"usr/lib/libvulkan_gfxstream.so",
		"usr/share/vulkan/icd.d/gfxstream_vk_icd.json",
	},
	["vulkan-mesa-implicit-layers"] = {
		"usr/lib/libVkLayer_MESA_device_select.so",
		"usr/share/vulkan/implicit_layer.d",
	},
	-- The other layers (device-select is removed first, as Arch Linux
	-- picks it before them).
	["vulkan-mesa-layers"] = {
		"usr/lib/libVkLayer_*.so",
		"usr/bin/mesa-*-control.py",
		"usr/share/vulkan/explicit_layer.d",
	},
	docs = { "usr/share/doc" },
}
local sub_names = {
	"main",
	"opencl",
	"vulkan-radeon",
	"vulkan-nouveau",
	"vulkan-swrast",
	"vulkan-virtio",
	"vulkan-dzn",
	"vulkan-gfxstream",
	"vulkan-mesa-implicit-layers",
	"vulkan-mesa-layers",
	"docs",
}
if x86 then
	split["vulkan-intel"] = {
		"usr/lib/libvulkan_intel.so",
		"usr/lib/libvulkan_intel_hasvk.so",
		"usr/share/vulkan/icd.d/intel_icd.json",
		"usr/share/vulkan/icd.d/intel_hasvk_icd.json",
	}
	table.insert(sub_names, 3, "vulkan-intel")
else
	for _, name in ipairs({ "vulkan-asahi", "vulkan-broadcom", "vulkan-freedreno", "vulkan-panfrost", "vulkan-powervr" }) do
		split[name] = arm_vulkan[name]
		table.insert(sub_names, name)
	end
end

--- A table with an empty list for every sub-package, and `values`.
local function per_sub(values)
	local t = {}
	for _, name in ipairs(sub_names) do
		t[name] = values[name] or {}
	end
	return t
end

local sources = {
	{
		url = "https://archive.mesa3d.org/mesa-" .. version .. ".tar.xz",
		sha512 = sha512,
		sig = ".sig",
		keys = signing_keys,
	},
	{
		url = "https://gitlab.freedesktop.org/virgl/venus-protocol/-/archive/v"
			.. venus
			.. "/venus-protocol-v"
			.. venus
			.. ".tar.gz",
		sha512 = venus_sha512,
	},
}
for _, c in ipairs(crates) do
	table.insert(sources, {
		url = "https://static.crates.io/crates/" .. c[1] .. "/" .. c[2] .. "/download",
		name = c[1] .. "-" .. c[2] .. ".tar.gz",
		sha256 = c[3],
		extract = false,
	})
end

metadata({
	name = "mesa",
	repo = "main",
	version = version,
	revision = revision,
	-- No link-time optimisation, as Arch Linux (options=(!lto)).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "Open-source OpenGL, Vulkan, OpenCL and VA-API drivers",
	website = "https://www.mesa3d.org/",
	git = "https://gitlab.freedesktop.org/mesa/mesa",
	license = "MIT AND BSD-3-Clause AND SGI-B-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Mesa 3D developers",
		website = "https://www.mesa3d.org/",
	},
	sub_packages = sub_names,
	main_subs = { "main" },
	sub_bins = per_sub({}),
	sub_provides = per_sub({
		main = { "libgbm.so", "libEGL_mesa.so", "libGLX_mesa.so" },
		opencl = { "libRusticlOpenCL.so" },
	}),
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-xlarge-amd64",
			linux = "saas-linux-xlarge-amd64",
		},
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libgbm.so.1", "libEGL_mesa.so.0", "libGLX_mesa.so.0" },
			hints = { dnf = "mesa-dri-drivers", pacman = "mesa", apt = "libgl1-mesa-dri" },
		},
		opencl = {
			hints = { dnf = "mesa-libOpenCL", pacman = "opencl-mesa", apt = "mesa-opencl-icd" },
		},
		["vulkan-radeon"] = {
			hints = { dnf = "mesa-vulkan-drivers", pacman = "vulkan-radeon", apt = "mesa-vulkan-drivers" },
		},
		["vulkan-swrast"] = {
			hints = { dnf = "mesa-vulkan-drivers", pacman = "vulkan-swrast", apt = "mesa-vulkan-drivers" },
		},
	},
	tags = { "c", "c++", "rust", "opengl", "vulkan", "opencl", "graphics", "drivers" },
	sources = sources,
})

-- What every Vulkan driver links (Arch Linux's depends for them).
local vulkan_deps = {
	"zoi:@core/expat",
	"zoi:@core/gcc:libgcc",
	"zoi:@core/gcc:libstdc++",
	"zoi:@core/glibc",
	"zoi:@core/libdrm",
	"zoi:@core/spirv-tools",
	"zoi:@core/systemd:libs",
	"zoi:@core/vulkan-icd-loader",
	"zoi:@core/wayland",
	"zoi:@core/xorg/libx11",
	"zoi:@core/xorg/libxcb",
	"zoi:@core/xorg/libxshmfence",
	"zoi:@core/xorg/xcb-util-keysyms",
	"zoi:@core/zlib",
	"zoi:@core/zstd",
	"zoi:@main/libdisplay-info",
	"zoi:@main/mesa:vulkan-mesa-implicit-layers",
}

--- The Vulkan drivers' dependencies, and `extra`.
local function with_vulkan_deps(extra)
	local deps = {}
	for _, d in ipairs(vulkan_deps) do
		table.insert(deps, d)
	end
	for _, d in ipairs(extra or {}) do
		table.insert(deps, d)
	end
	return { required = deps, optional = { "zoi:@main/mesa:vulkan-mesa-layers: additional Vulkan layers" } }
end

local runtime = {
	main = {
		required = {
			"zoi:@core/elfutils:libelf",
			"zoi:@core/expat",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libdrm",
			"zoi:@core/llvm:libs",
			"zoi:@core/lm_sensors",
			"zoi:@core/spirv-tools",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxcb",
			"zoi:@core/xorg/libxext",
			"zoi:@core/xorg/libxshmfence",
			"zoi:@core/xorg/libxxf86vm",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
			"zoi:@main/libglvnd",
		},
	},
	opencl = {
		required = {
			"zoi:@core/elfutils:libelf",
			"zoi:@core/expat",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libdrm",
			"zoi:@core/llvm:clang-libs",
			"zoi:@core/llvm:libs",
			"zoi:@core/spirv-tools",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
			-- the OpenCL C library, /usr/share/clc
			"zoi:@main/libclc",
			"zoi:@main/spirv-llvm-translator",
		},
		optional = {
			"zoi:@core/ocl-icd: the OpenCL ICD loader programs link",
			"zoi:@core/opencl-headers: headers for OpenCL development",
		},
	},
	["vulkan-radeon"] = with_vulkan_deps({ "zoi:@core/elfutils:libelf", "zoi:@core/llvm:libs" }),
	["vulkan-nouveau"] = with_vulkan_deps({ "zoi:@core/elfutils:libelf" }),
	["vulkan-swrast"] = with_vulkan_deps({ "zoi:@core/llvm:libs" }),
	["vulkan-virtio"] = with_vulkan_deps(),
	["vulkan-dzn"] = with_vulkan_deps(),
	["vulkan-gfxstream"] = with_vulkan_deps(),
	["vulkan-mesa-implicit-layers"] = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libdrm",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libxcb",
		},
	},
	["vulkan-mesa-layers"] = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libpng",
			-- the mesa-*-control.py scripts
			"zoi:@core/python",
		},
	},
	docs = {},
}
if x86 then
	runtime["vulkan-intel"] = with_vulkan_deps()
else
	for name in pairs(arm_vulkan) do
		runtime[name] = with_vulkan_deps()
	end
end

local build_deps = {
	"zoi:@core/cmake",
	"zoi:@core/elfutils",
	"zoi:@core/elfutils:libelf",
	"zoi:@core/expat",
	"zoi:@core/gcc",
	"zoi:@core/glslang",
	"zoi:@core/libdrm",
	-- libdrm_intel's pkg-config file requires it
	"zoi:@core/libpciaccess:dev",
	"zoi:@core/libpng",
	"zoi:@core/libva",
	"zoi:@core/libxml2",
	"zoi:@core/llvm",
	"zoi:@core/llvm:clang",
	"zoi:@core/llvm:clang-libs",
	"zoi:@core/llvm:libs",
	"zoi:@core/lm_sensors",
	"zoi:@core/meson",
	"zoi:@core/ninja",
	"zoi:@core/pkgconf",
	"zoi:@core/python",
	"zoi:@core/python/lxml",
	"zoi:@core/python/mako",
	"zoi:@core/python/packaging",
	"zoi:@core/python/ply",
	"zoi:@core/python/pycparser",
	"zoi:@core/python/pyyaml",
	-- the HTML documentation
	"zoi:@core/python/sphinx",
	"zoi:@core/rust",
	"zoi:@core/rust-bindgen",
	"zoi:@core/spirv-tools",
	"zoi:@core/systemd:libs",
	"zoi:@core/valgrind:dev",
	"zoi:@core/vulkan-icd-loader",
	"zoi:@core/wayland",
	"zoi:@core/wayland-protocols",
	"zoi:@core/xorg/libx11:dev",
	"zoi:@core/xorg/libxcb:dev",
	"zoi:@core/xorg/libxext:dev",
	"zoi:@core/xorg/libxfixes:dev",
	"zoi:@core/xorg/libxrandr:dev",
	"zoi:@core/xorg/libxshmfence:dev",
	"zoi:@core/xorg/libxxf86vm:dev",
	"zoi:@core/xorg/xcb-util-keysyms:dev",
	"zoi:@core/xorg/xorgproto",
	"zoi:@core/zlib",
	"zoi:@core/zstd",
	"zoi:@main/directx-headers",
	"zoi:@main/graphviz",
	"zoi:@main/libclc",
	"zoi:@main/libdisplay-info",
	"zoi:@main/libglvnd",
	"zoi:@main/python/sphinx-hawkmoth",
	"zoi:@main/rust/cbindgen",
	"zoi:@main/spirv-llvm-translator",
}

dependencies({
	build = {
		types = {
			source = {
				required = build_deps,
			},
		},
	},
	runtime = {
		sub_packages = runtime,
	},
	test = {
		required = {
			"zoi:@core/ocl-icd:dev",
			"zoi:@core/opencl-headers",
			"zoi:@core/vulkan-headers",
		},
	},
})

local src = "mesa-" .. version

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: the distribution's release in the version string.
		sh.run([[echo "$VER-zoi$REV" > "$SRC/VERSION"]], { SRC = src, VER = version, REV = revision })
		-- Where the wrap looks for it before it would download it.
		sh.run(
			[[
			grep -qx "directory = venus-protocol-$VENUS" "$SRC/subprojects/venus-protocol.wrap"
			mv "venus-protocol-v$VENUS" "$SRC/subprojects/venus-protocol-$VENUS"
		]],
			{ SRC = src, VENUS = venus }
		)
	end)
end

function build()
	once.run("built", function()
		local gallium, vulkan, layers, extra
		if x86 then
			gallium = "all"
			vulkan = "amd,intel,intel_hasvk,swrast,virtio,nouveau,microsoft-experimental,gfxstream"
			layers = "device-select,intel-nullhw,overlay,screenshot,vram-report-limit"
			extra = { "-Dintel-rt=enabled", "-Dintel-virtio-experimental=true" }
		else
			-- Every driver that builds on ARM hosts (the Intel and VMware
			-- drivers are x86 only).
			gallium = "radeonsi,r300,r600,nouveau,virgl,zink,llvmpipe,softpipe,d3d12,"
				.. "freedreno,panfrost,lima,v3d,vc4,etnaviv,tegra,asahi"
			vulkan = "amd,swrast,virtio,nouveau,microsoft-experimental,gfxstream,"
				.. "freedreno,panfrost,broadcom,imagination,asahi"
			layers = "device-select,overlay,screenshot,vram-report-limit"
			extra = { "-Dintel-rt=disabled" }
		end
		-- arch-meson's defaults (as lua-utils/meson.lua), with Arch Linux's
		-- options; the crates are found in the package cache (BUILD_DIR,
		-- where the sources are saved). The output is too long for CI's log
		-- (quiet), so it goes to files and only a failure prints its end.
		sh.run(
			[[
			export MESON_PACKAGE_CACHE_DIR="$PWD"
			failed() {
				grep -m 3 -A 40 '^FAILED:' "$1" >&2 || true
				tail -n 120 "$1" >&2
				exit 1
			}
			meson setup "$SRC" build \
				--prefix=/usr \
				--libdir=lib \
				--libexecdir=lib \
				--sbindir=bin \
				--buildtype=plain \
				--auto-features=enabled \
				--wrap-mode=nodownload \
				-Db_pie=true \
				--optimization=2 \
				-Db_ndebug=true \
				-Damdgpu-virtio=true \
				-Dandroid-libbacktrace=disabled \
				-Dfreedreno-kmds=msm,virtio \
				-Dgallium-drivers="$GALLIUM" \
				-Dgallium-extra-hud=true \
				-Dgallium-mediafoundation=disabled \
				-Dgallium-rusticl=true \
				-Dgallium-rusticl-enable-drivers=asahi,freedreno,panfrost,radeonsi \
				-Dhtml-docs=enabled \
				-Dlibunwind=disabled \
				-Dmicrosoft-clc=disabled \
				-Dpanfrost-virtio=false \
				-Dvalgrind=enabled \
				-Dvideo-codecs=all \
				-Dvulkan-drivers="$VULKAN" \
				-Dvulkan-layers="$LAYERS" \
				-Dvulkan-manifest-per-architecture=false \
				$EXTRA >setup.log 2>&1 || failed setup.log
			meson compile -C build -j"$(nproc)" >compile.log 2>&1 || failed compile.log
		]],
			{
				SRC = src,
				GALLIUM = gallium,
				VULKAN = vulkan,
				LAYERS = layers,
				EXTRA = table.concat(extra, " "),
			}
		)
	end)
end

--- Keeps `paths` of the staged root (optional ones when they exist).
local function keep(paths)
	local lines = { [[keep="$(mktemp -d)"]] }
	for _, path in ipairs(paths) do
		local optional = path:sub(1, 1) == "?"
		local p = optional and path:sub(2) or path
		assert(p:match("^[%w%._%+%-/%*]+$"), "mesa: bad path " .. p)
		table.insert(lines, 'for f in "$ROOT"/' .. p .. "; do")
		if optional then
			table.insert(lines, '\t[ -e "$f" ] || [ -L "$f" ] || continue')
		else
			table.insert(lines, '\t[ -e "$f" ] || [ -L "$f" ] || { echo "missing: ' .. p .. '" >&2; exit 1; }')
		end
		table.insert(lines, '\trel="${f#"$ROOT"/}"; mkdir -p "$keep/$(dirname "$rel")"; mv "$f" "$keep/$rel"')
		table.insert(lines, "done")
	end
	table.insert(lines, [[find "$ROOT" -mindepth 1 -maxdepth 1 -exec rm -r {} +]])
	table.insert(lines, [[cp -a "$keep"/. "$ROOT"/ && rm -r "$keep"]])
	sh.run(table.concat(lines, "\n"))
end

--- Deletes `paths` of the staged root (all of them optional).
local function remove(paths)
	local lines = {}
	for _, path in ipairs(paths) do
		local p = path:gsub("^%?", "")
		assert(p:match("^[%w%._%+%-/%*]+$"), "mesa: bad path " .. p)
		table.insert(lines, 'rm -rf -- "$ROOT"/' .. p)
	end
	sh.run(table.concat(lines, "\n"))
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[meson install -C build --destdir "$ROOT" --no-rebuild]])
	if sub == "main" then
		local others = {}
		for _, paths in pairs(split) do
			for _, path in ipairs(paths) do
				table.insert(others, path)
			end
		end
		remove(others)
		sh.run([[find "$ROOT" -mindepth 1 -type d -empty -delete]])
		-- As Arch Linux: indirect rendering goes through Mesa's GLX vendor.
		sh.run([[ln -sr "$ROOT/usr/lib/libGLX_mesa.so.0" "$ROOT/usr/lib/libGLX_indirect.so.0"]])
	else
		if sub == "vulkan-mesa-layers" then
			remove(split["vulkan-mesa-implicit-layers"])
		end
		keep(split[sub])
	end

	zlicense(src .. "/docs/license.rst")
end

-- The test programs: an EGL context on the surfaceless platform (no display
-- needed) rendered by llvmpipe, a Vulkan instance listing lavapipe, and an
-- OpenCL platform with Rusticl's llvmpipe device.
local egl_check = [==[
#include <stdio.h>
#include <string.h>
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GL/gl.h>
int main(void) {
	PFNEGLGETPLATFORMDISPLAYEXTPROC get_display =
		(PFNEGLGETPLATFORMDISPLAYEXTPROC)eglGetProcAddress("eglGetPlatformDisplayEXT");
	EGLDisplay d = get_display(EGL_PLATFORM_SURFACELESS_MESA, EGL_DEFAULT_DISPLAY, NULL);
	EGLint major, minor, n;
	EGLConfig c;
	if (!eglInitialize(d, &major, &minor)) return 1;
	if (strcmp(eglQueryString(d, EGL_VENDOR), "Mesa Project") != 0) return 2;
	eglBindAPI(EGL_OPENGL_API);
	/* EGL looks for window configs by default; this platform has none. */
	const EGLint attrs[] = { EGL_SURFACE_TYPE, EGL_PBUFFER_BIT,
		EGL_RENDERABLE_TYPE, EGL_OPENGL_BIT, EGL_NONE };
	if (!eglChooseConfig(d, attrs, &c, 1, &n) || n < 1) return 3;
	EGLContext ctx = eglCreateContext(d, c, EGL_NO_CONTEXT, NULL);
	if (!eglMakeCurrent(d, EGL_NO_SURFACE, EGL_NO_SURFACE, ctx)) return 4;
	const GLubyte *(*get_string)(GLenum) = (const GLubyte *(*)(GLenum))eglGetProcAddress("glGetString");
	printf("%s\n", (const char *)get_string(GL_RENDERER));
	return strstr((const char *)get_string(GL_RENDERER), "llvmpipe") == NULL;
}
]==]

local vulkan_check = [==[
#include <stdio.h>
#include <vulkan/vulkan.h>
int main(void) {
	VkInstanceCreateInfo info = { .sType = VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO };
	VkInstance inst;
	uint32_t n = 1;
	VkPhysicalDevice dev;
	VkPhysicalDeviceProperties props;
	if (vkCreateInstance(&info, NULL, &inst) != VK_SUCCESS) return 1;
	vkEnumeratePhysicalDevices(inst, &n, &dev);
	if (n < 1) return 2;
	vkGetPhysicalDeviceProperties(dev, &props);
	printf("%s\n", props.deviceName);
	return props.deviceType != VK_PHYSICAL_DEVICE_TYPE_CPU;
}
]==]

local opencl_check = [==[
#define CL_TARGET_OPENCL_VERSION 300
#include <stdio.h>
#include <CL/cl.h>
int main(void) {
	cl_platform_id p;
	cl_uint n = 0;
	char name[256];
	if (clGetPlatformIDs(1, &p, &n) != CL_SUCCESS || n < 1) return 1;
	clGetPlatformInfo(p, CL_PLATFORM_NAME, sizeof(name), name, NULL);
	printf("%s\n", name);
	return clGetDeviceIDs(p, CL_DEVICE_TYPE_ALL, 0, NULL, &n) != CL_SUCCESS || n < 1;
}
]==]

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			export __EGL_VENDOR_LIBRARY_FILENAMES="$ROOT/usr/share/glvnd/egl_vendor.d/50_mesa.json"
			export GBM_BACKENDS_PATH="$ROOT/usr/lib/gbm" LIBGL_DRIVERS_PATH="$ROOT/usr/lib/dri"
			export LIBGL_ALWAYS_SOFTWARE=1
			printf '%s' "$EGL_CHECK" > "$W/egl.c"
			cc "$W/egl.c" -o "$W/egl" -lEGL
			"$W/egl"
			test -L "$ROOT/usr/lib/libGLX_indirect.so.0"
			test -e "$ROOT/usr/lib/libgbm.so.1"
			test -e "$ROOT/usr/lib/dri/radeonsi_drv_video.so"
			readelf -d "$ROOT"/usr/lib/libgallium-*.so | grep -q 'libLLVM'
			if ls "$ROOT"/usr/lib/libvulkan_*.so 2>/dev/null; then exit 1; fi
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" gbm dri
		]],
		opencl = [[
			sed "s|^/usr/lib/|$ROOT/usr/lib/|; s|^libRusticl|$ROOT/usr/lib/libRusticl|" \
				"$ROOT/etc/OpenCL/vendors/rusticl.icd" > "$W/rusticl.icd"
			printf '%s' "$CL_CHECK" > "$W/cl.c"
			cc "$W/cl.c" -o "$W/cl" -lOpenCL
			LD_LIBRARY_PATH="$ROOT/usr/lib" OCL_ICD_VENDORS="$W" RUSTICL_ENABLE=llvmpipe "$W/cl" | grep -q rusticl
		]],
		docs = [[
			test -s "$ROOT/usr/share/doc/mesa/index.html"
			grep -q 'Mesa' "$ROOT/usr/share/doc/mesa/index.html"
		]],
		["vulkan-swrast"] = [[
			# It names the library alone, for the loader to find in /usr/lib.
			sed "s|\"libvulkan_lvp.so\"|\"$ROOT/usr/lib/libvulkan_lvp.so\"|" \
				"$ROOT/usr/share/vulkan/icd.d/lvp_icd.json" > "$W/lvp_icd.json"
			grep -q "$ROOT/usr/lib/libvulkan_lvp.so" "$W/lvp_icd.json"
			printf '%s' "$VK_CHECK" > "$W/vk.c"
			cc "$W/vk.c" -o "$W/vk" -lvulkan
			VK_LOADER_DEBUG=error VK_DRIVER_FILES="$W/lvp_icd.json" VK_LOADER_LAYERS_DISABLE='~implicit~' "$W/vk" | grep -q llvmpipe
		]],
	}
	local script = checks[sub]
	if not script then
		-- Each file of the sub-package is staged; libraries are ELF objects
		-- and ICD and layer descriptions name a library.
		script = [[
			for f in $PATHS; do
				for g in "$ROOT"/$f; do
					test -e "$g" || test -L "$g"
					case "$g" in
					*.so) readelf -d "$g" >/dev/null ;;
					*.json) grep -q '"library_path"' "$g" ;;
					esac
				done
			done
		]]
	end
	local paths = {}
	for _, p in ipairs(split[sub] or {}) do
		if p:sub(1, 1) ~= "?" then
			table.insert(paths, p)
		end
	end
	sh.run(
		[[
		W="$(mktemp -d "$PWD/mesa-test.XXXXXX")"
		]] .. script .. [[

		rm -rf "$W"
	]],
		{
			EGL_CHECK = egl_check,
			VK_CHECK = vulkan_check,
			CL_CHECK = opencl_check,
			PATHS = table.concat(paths, " "),
		}
	)
	return true
end
