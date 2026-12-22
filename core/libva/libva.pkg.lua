local version = ZOI.VERSION or "2.24.1"
local sh = REQUIRE("sh")
-- GitHub's archive of the 2.24.1 tag, pinned by hash; it matches Alpine
-- Linux's APKBUILD (sha512). Upstream publishes no signature (Arch Linux
-- builds the git tag).
local sha512 =
	"368bca5a0d3f0989a51d663e20027f7ab7c705d6204ec54a65a1457236c5930fd816b3d7618078f3495d73e944341b71a48f0fbdca4d036de0a54cee77438515"

-- As Arch Linux: libva with its DRM, X11, Wayland and GLX back ends
-- (libva-glx links libGL from @main/libglvnd), message output compiled in
-- (ENABLE_VA_MESSAGING, which has no Meson option) and /etc/libva.conf
-- setting the messaging level to errors only. The drivers (@main/mesa's
-- radeonsi and nouveau, @main/intel-media-driver) are found in
-- /usr/lib/dri at run time. Upstream's tests need googletest.
-- No build cycle: mesa builds against libva, but libglvnd only suggests
-- mesa (optional), so libva -> libglvnd does not lead back here.

metadata({
	name = "libva",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Video Acceleration (VA) API for Linux",
	website = "https://intel.github.io/libva/",
	git = "https://github.com/intel/libva",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation",
		website = "https://github.com/intel/libva",
	},
	provides = { "libva.so", "libva-drm.so", "libva-glx.so", "libva-wayland.so", "libva-x11.so" },
	backup = { "${usrroot}/etc/libva.conf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libva.so.2", "libva-drm.so.2" },
		hints = { dnf = "libva", pacman = "libva", apt = "libva2" },
	},
	tags = { "c", "library", "video", "vaapi", "hardware-acceleration" },
	sources = {
		{
			url = "https://github.com/intel/libva/archive/" .. version .. ".tar.gz",
			name = "libva-" .. version .. ".tar.gz",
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
					"zoi:@core/libdrm",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					-- libGL and gl.pc, for libva-glx
					"zoi:@main/libglvnd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libdrm",
			"zoi:@main/libglvnd",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxcb",
			"zoi:@core/xorg/libxext",
			"zoi:@core/xorg/libxfixes",
		},
	},
})

local src = "libva-" .. version

function build()
	-- arch-meson's defaults (as lua-utils/meson.lua), with the messaging
	-- define in CFLAGS.
	sh.run(
		[[
		export CFLAGS="${CFLAGS:-} -DENABLE_VA_MESSAGING"
		meson setup "$SRC" build \
			--prefix=/usr \
			--libdir=lib \
			--libexecdir=lib \
			--sbindir=bin \
			--buildtype=plain \
			--auto-features=enabled \
			--wrap-mode=nodownload \
			-Db_pie=true \
			-Dwith_x11=yes \
			-Dwith_wayland=yes \
			-Dwith_glx=yes \
			-Ddisable_drm=false \
			-Denable_docs=false
		meson compile -C build -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run([[
		meson install -C build --destdir "$ROOT"
		install -Dm644 /dev/stdin "$ROOT/etc/libva.conf" <<'EOF'
LIBVA_MESSAGING_LEVEL=1
EOF
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- A program linked against the staged libraries gets libva's version
	-- and an error string, and the pkg-config files resolve.
	sh.run(
		[[
		w="$(mktemp -d "$PWD/libva-test.XXXXXX")"
		cat > "$w/t.c" <<'EOF'
#include <stdio.h>
#include <va/va.h>
#include <va/va_drm.h>
int main(void) {
	printf("%d.%d\n", VA_MAJOR_VERSION, VA_MINOR_VERSION);
	return vaErrorStr(VA_STATUS_SUCCESS) == NULL;
}
EOF
		cc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lva -lva-drm
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
		test -e "$ROOT/usr/lib/libva-wayland.so.2"
		test -e "$ROOT/usr/lib/libva-x11.so.2"
		readelf -d "$ROOT/usr/lib/libva-glx.so.2" | grep -q 'NEEDED.*\[libGL\.so'
		test -f "$ROOT/usr/include/va/va_glx.h"
		grep -q '^LIBVA_MESSAGING_LEVEL=1$' "$ROOT/etc/libva.conf"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libva libva-drm libva-x11 libva-wayland libva-glx
		rm -rf "$w"
	]]
	)
	return true
end
