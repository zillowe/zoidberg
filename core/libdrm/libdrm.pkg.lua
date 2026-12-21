local version = ZOI.VERSION or "2.4.134"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"ef2abddea59d1e93c83a48de920431b839ab50d6071ef4da3cf126e7d64ba7b235f2e34e1169d49ad9de2937a0a18acd66bb8d324b067239b1136e0ddbe792a1"
-- Simon Ser, who signs libdrm releases (listed by Arch Linux); the committed
-- key is keys.openpgp.org's copy, whose bindings are current.
local signing_keys = {
	"34FF9526CFEF0E97A340E2E40FDE7BE0E88F5E48",
}
local x86 = SYSTEM.ARCH == "amd64"

-- As Arch Linux builds it (udev device nodes, the test programs such as
-- modetest installed, manual pages with rst2man), with the license text Arch
-- Linux ships (files/LICENSE.MIT; the tarball has none). The drivers follow
-- the architecture: on amd64, as Arch Linux, Intel, Radeon, AMDGPU, Nouveau
-- and VMware, without the ARM SoC drivers; on arm64, without Intel (x86 only)
-- and with Freedreno, VC4, Etnaviv and Tegra, as Arch Linux ARM. modetest
-- draws its test patterns with Cairo (main/cairo, which does not use libdrm,
-- so no cycle): a build dependency and, as Arch Linux, an optional runtime
-- one. Not built: the Valgrind annotations (as Arch Linux).

local build_deps = {
	"zoi:@core/gcc",
	"zoi:@core/meson",
	"zoi:@core/ninja",
	"zoi:@core/pkgconf",
	-- rst2man, for the manual pages
	"zoi:@core/python/docutils",
	-- modetest's test patterns
	"zoi:@main/cairo:dev",
}
local run_deps = { "zoi:@core/glibc" }
if x86 then
	-- libdrm_intel finds devices through libpciaccess.
	table.insert(build_deps, "zoi:@core/libpciaccess:dev")
	table.insert(run_deps, "zoi:@core/libpciaccess")
end

metadata({
	name = "libdrm",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Userspace interface to kernel DRM services",
	website = "https://dri.freedesktop.org/",
	git = "https://gitlab.freedesktop.org/mesa/libdrm",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Mesa and DRI developers",
		website = "https://dri.freedesktop.org/",
	},
	provides = { "libdrm.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libdrm.so.2" },
		hints = { dnf = "libdrm", pacman = "libdrm" },
	},
	tags = { "c", "library", "graphics", "drm", "kms" },
	sources = {
		{
			url = "https://dri.freedesktop.org/libdrm/libdrm-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = build_deps,
			},
		},
	},
	runtime = {
		required = run_deps,
		optional = {
			"zoi:@main/cairo:for modetest's test patterns",
		},
	},
})

local src = "libdrm-" .. version

function build()
	local arm = x86 and "disabled" or "enabled"
	meson.setup(src, "build", {
		"-Dudev=true",
		"-Dintel=" .. (x86 and "enabled" or "disabled"),
		"-Detnaviv=" .. arm,
		"-Dfreedreno=" .. arm,
		"-Dvc4=" .. arm,
		"-Dtegra=" .. arm,
		"-Domap=disabled",
		"-Dexynos=disabled",
		"-Dfreedreno-kgsl=false",
		"-Dcairo-tests=enabled",
		"-Dvalgrind=disabled",
		"-Dman-pages=enabled",
		"-Dinstall-test-programs=true",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense("${pkgluadir}/files/LICENSE.MIT")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged files.
	sh.run(
		[[
		meson test -C build --print-errorlogs
		test -e "$ROOT/usr/lib/libdrm.so.2"
		test -e "$ROOT/usr/lib/libdrm_amdgpu.so.1"
		test -f "$ROOT/usr/share/libdrm/amdgpu.ids"
		test -x "$ROOT/usr/bin/modetest"
		readelf -d "$ROOT/usr/bin/modetest" | grep -q 'libcairo'
		ls "$ROOT"/usr/share/man/man7/drm.7* >/dev/null
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libdrm)" = "$VER"
		if [ "$X86" = 1 ]; then test -e "$ROOT/usr/lib/libdrm_intel.so.1"; fi
	]],
		{ VER = version, X86 = x86 and "1" or "0" }
	)
	return true
end
