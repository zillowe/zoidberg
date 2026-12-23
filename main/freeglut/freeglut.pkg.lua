local version = ZOI.VERSION or "3.8.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- Upstream's release tarball (SourceForge), pinned by hash; it matches
-- Alpine Linux's APKBUILD (sha512). Not signed (Arch Linux builds the git
-- tag).
local sha512 =
	"2726ff978f11e17680fa01aa21c263f5154e9f0185021ec58e89ae006a5d093e062e68c66c709307a709e44823ee7b1f265ae450dd03cae616a2acefdeba7748"

-- As Arch Linux: the shared library only (the X11 back end, through
-- @main/libglvnd's libGL), the demos left uninstalled, and freeglut.pc as a
-- link to glut.pc.

metadata({
	name = "freeglut",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Free OpenGL Utility Toolkit",
	website = "https://freeglut.sourceforge.net/",
	git = "https://github.com/FreeGLUTProject/freeglut",
	license = "X11",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pawel W. Olszta and the freeglut contributors",
		website = "https://freeglut.sourceforge.net/",
	},
	provides = { "libglut.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libglut.so.3" },
		hints = { dnf = "freeglut", pacman = "freeglut", apt = "libglut3.12" },
	},
	tags = { "c", "library", "opengl", "graphics", "x11" },
	sources = {
		{
			-- The same file; SourceForge sometimes sends another one instead.
			url = {
				"https://github.com/FreeGLUTProject/freeglut/releases/download/v" .. version .. "/freeglut-" .. version .. ".tar.gz",
				"https://downloads.sourceforge.net/freeglut/freeglut-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxxf86vm:dev",
					"zoi:@main/glu",
					"zoi:@main/libglvnd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxi",
			"zoi:@core/xorg/libxrandr",
			"zoi:@core/xorg/libxxf86vm",
			-- glut.h includes glu.h
			"zoi:@main/glu",
			"zoi:@main/libglvnd",
		},
	},
})

local src = "freeglut-" .. version

function build()
	cmake.configure(src, "build", { "-DFREEGLUT_BUILD_STATIC_LIBS=OFF" })
	cmake.build("build")
end

function package()
	cmake.install("build")
	sh.run([[ln -s glut.pc "$ROOT/usr/lib/pkgconfig/freeglut.pc"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then a program builds
	-- against the staged headers and library through pkg-config (running
	-- it needs a display).
	sh.run([[
		ctest --test-dir build --output-on-failure
		w="$(mktemp -d "$PWD/freeglut-test.XXXXXX")"
		printf '#include <GL/freeglut.h>\nint main(int c, char **v) { glutInit(&c, v); return 0; }\n' > "$w/t.c"
		export PKG_CONFIG_PATH="$ROOT/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$ROOT"
		cc "$w/t.c" -o "$w/t" $(pkg-config --cflags --libs freeglut)
		readelf -d "$w/t" | grep -q 'libglut.so.3'
		! test -e "$ROOT/usr/lib/libglut.a"
		rm -rf "$w"
	]])
	return true
end
