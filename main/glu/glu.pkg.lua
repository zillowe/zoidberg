local version = ZOI.VERSION or "9.0.3"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums (and Alpine Linux's); the release is also
-- checked against its signature.
local sha512 =
	"b2781059c0e176192c3fc0d7244645020937a463311171efddb9f35fb94ee43faabcf627fa7f429d48fceaf6dd9c5adb69c86c7a21ec4ea490f4ab143d52e3ba"
-- Eric Engestrom, who signed this release (listed by Arch Linux); the
-- committed key is keys.openpgp.org's copy.
local signing_keys = {
	"57551DE15B968F6341C248F68D8E31AFC32428A6",
}

-- As Arch Linux: the OpenGL utility library, shared only, against
-- @main/libglvnd's libGL.

metadata({
	name = "glu",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Mesa OpenGL utility library",
	website = "https://gitlab.freedesktop.org/mesa/glu",
	git = "https://gitlab.freedesktop.org/mesa/glu",
	license = "SGI-B-2.0 AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Mesa 3D developers",
		website = "https://www.mesa3d.org/",
	},
	provides = { "libGLU.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libGLU.so.1" },
		hints = { dnf = "mesa-libGLU", pacman = "glu", apt = "libglu1-mesa" },
	},
	tags = { "c++", "library", "opengl", "graphics" },
	sources = {
		{
			url = "https://mesa.freedesktop.org/archive/glu/glu-" .. version .. ".tar.xz",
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
				required = {
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/libglvnd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/libglvnd",
		},
	},
})

local src = "glu-" .. version

function build()
	meson.setup(src, "build", { "-Ddefault_library=shared" })
	meson.compile("build")
end

function package()
	meson.install("build")
	-- There is no license file: the SGI Free Software License B notice is
	-- in the sources' headers, glu.h's among them (Arch Linux writes the
	-- licenses' names only).
	zlicense(src .. "/include/GL/glu.h")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then a program linked
	-- against the staged library gets GLU's error strings (no GL context
	-- needed).
	sh.run(
		[[
		meson test -C build --print-errorlogs
		w="$(mktemp -d "$PWD/glu-test.XXXXXX")"
		cat > "$w/t.c" <<'EOF'
#include <string.h>
#include <GL/glu.h>
int main(void) {
	return strcmp((const char *)gluErrorString(GLU_OUT_OF_MEMORY), "out of memory") != 0;
}
EOF
		cc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lGLU
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion glu)" = "$VER"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
