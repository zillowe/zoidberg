local version = ZOI.VERSION or "1.7.1"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GitLab's archive of the v1.7.1 tag, pinned by hash; it matches Arch
-- Linux's sha512sums. Upstream publishes no signature.
local sha512 =
	"9b64cf0a09a6b02f93e9d6a4eb610dc37375eb47df240f3383bf709a10b2e68333a4e5af58257942776b439e3c0a2faf831f38ead5e7d9c1c538e5f6eb59432f"

-- As Arch Linux: the vendor-neutral dispatch libraries (libGL, libEGL,
-- libGLX, libOpenGL, libGLESv2, libGLdispatch) with their headers and
-- pkg-config files, without GLES 1 (-Dgles1=false). The license is the text
-- Arch Linux takes from upstream's README (files/LICENSE, the same file).
-- The drivers come from @main/mesa (libGLX_mesa, libEGL_mesa), which is
-- built against this package; Arch Linux makes libglvnd depend on mesa,
-- here it is optional so the two do not depend on each other.

metadata({
	name = "libglvnd",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The GL Vendor-Neutral Dispatch library",
	website = "https://gitlab.freedesktop.org/glvnd/libglvnd",
	git = "https://gitlab.freedesktop.org/glvnd/libglvnd",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "NVIDIA Corporation and the libglvnd contributors",
		website = "https://gitlab.freedesktop.org/glvnd/libglvnd",
	},
	provides = {
		"libEGL.so",
		"libGL.so",
		"libGLESv2.so",
		"libGLX.so",
		"libGLdispatch.so",
		"libOpenGL.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libGL.so.1", "libEGL.so.1", "libGLESv2.so.2", "libOpenGL.so.0" },
		hints = { dnf = "libglvnd", pacman = "libglvnd", apt = "libglvnd0" },
	},
	tags = { "c", "library", "opengl", "egl", "graphics" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/glvnd/libglvnd/-/archive/v"
				.. version
				.. "/libglvnd-v"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/python",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxext",
		},
		optional = {
			"zoi:@main/mesa: the OpenGL and EGL drivers",
		},
	},
})

local src = "libglvnd-v" .. version

function build()
	meson.setup(src, "build", { "-Dgles1=false" })
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense("${pkgluadir}/files/LICENSE")
end

function test()
	-- Upstream's tests with dummy vendor libraries, without the glx ones:
	-- they need an X server, and Xvfb (@main/xorg/xvfb) is built with this
	-- package. Of those only the symbols check runs without one. Then
	-- libEGL's own version, answered without any vendor installed.
	sh.run([[
		meson test -C build --print-errorlogs --no-suite glx
		meson test -C build --print-errorlogs --suite symbols
		w="$(mktemp -d "$PWD/libglvnd-test.XXXXXX")"
		cat > "$w/t.c" <<'EOF'
#include <stdio.h>
#include <string.h>
#include <EGL/egl.h>
int main(void) {
	const char *version = eglQueryString(EGL_NO_DISPLAY, EGL_VERSION);
	return version == NULL || strstr(version, "libglvnd") == NULL;
}
EOF
		cc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" \
			-Wl,-rpath-link,"$ROOT/usr/lib" -lEGL
		LD_LIBRARY_PATH="$ROOT/usr/lib" __EGL_VENDOR_LIBRARY_DIRS="$w" "$w/t"
		for lib in libGL.so.1 libGLX.so.0 libOpenGL.so.0 libGLESv2.so.2 libGLdispatch.so.0; do
			test -e "$ROOT/usr/lib/$lib"
		done
		! test -e "$ROOT/usr/lib/libGLESv1_CM.so.1"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" gl egl glesv2 glx opengl libglvnd
		rm -rf "$w"
	]])
	return true
end
