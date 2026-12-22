local version = ZOI.VERSION or "9.0.0"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums (and Alpine Linux's). The release is
-- signed by Erik Faye-Lund (FF4CF638C624C3CF21ED2CF227EF763A2AA39F96, listed
-- by Arch Linux), whose key keys.openpgp.org does not serve, so the hash is
-- pinned without a signature check.
local sha512 =
	"af33ef72a521416e39d93370b2b4ccb768f08084c9e4c0aa62868210d9465c858e5cb8e5d23952295a3073946f609eb8723ee60b39dd9fb6696c4e45aafbb2c1"

-- Arch Linux's mesa-utils: the essential programs of mesa-demos (glxinfo,
-- glxgears, eglinfo, es2_info and the EGL, GLES 2 and Vulkan gears and
-- triangles for X11, Wayland and KMS), built as Arch Linux builds
-- mesa-demos (without GLES 1 and OSMesa). Arch Linux's mesa-demos package
-- (the other demos, with GLU and freeglut) is not made: nothing in the
-- desktop needs it. The license is the text Arch Linux takes from Mesa's
-- documentation (files/LICENSE, the same file).

local programs = {
	"src/egl/opengl/eglinfo",
	"src/egl/opengl/eglgears_wayland",
	"src/egl/opengl/eglgears_x11",
	"src/egl/opengl/eglkms",
	"src/egl/opengl/egltri_wayland",
	"src/egl/opengl/egltri_x11",
	"src/egl/opengl/peglgears",
	"src/egl/opengl/xeglgears",
	"src/egl/opengl/xeglthreads",
	"src/egl/opengles2/es2_info",
	"src/egl/opengles2/es2gears_wayland",
	"src/egl/opengles2/es2gears_x11",
	"src/egl/opengles2/es2tri",
	"src/xdemos/glxinfo",
	"src/xdemos/glxgears",
	"src/vulkan/vkgears",
}

metadata({
	name = "mesa-utils",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Essential Mesa utilities",
	website = "https://www.mesa3d.org/",
	git = "https://gitlab.freedesktop.org/mesa/demos",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Mesa 3D developers",
		website = "https://www.mesa3d.org/",
	},
	bins = {
		"eglinfo",
		"eglgears_wayland",
		"eglgears_x11",
		"eglkms",
		"egltri_wayland",
		"egltri_x11",
		"es2_info",
		"es2gears_wayland",
		"es2gears_x11",
		"es2tri",
		"glxgears",
		"glxinfo",
		"peglgears",
		"vkgears",
		"xeglgears",
		"xeglthreads",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "glxinfo", "eglinfo" },
		hints = { dnf = "glx-utils", pacman = "mesa-utils", apt = "mesa-utils" },
	},
	tags = { "c", "cli", "opengl", "egl", "vulkan", "graphics" },
	sources = {
		{
			url = "https://archive.mesa3d.org/demos/mesa-demos-" .. version .. ".tar.xz",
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
					"zoi:@core/glslang",
					"zoi:@core/libdrm",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vulkan-headers",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@main/freeglut",
					"zoi:@main/glu",
					"zoi:@main/libdecor",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libdrm",
			"zoi:@core/libxkbcommon",
			"zoi:@core/libxkbcommon:x11",
			"zoi:@core/vulkan-icd-loader",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxcb",
			"zoi:@main/libdecor",
			"zoi:@main/libglvnd",
		},
	},
})

local src = "mesa-demos-" .. version

function build()
	meson.setup(src, "build", { "-Dgles1=disabled", "-Dosmesa=disabled" })
	meson.compile("build")
end

function package()
	sh.run(
		[[
		for p in $PROGRAMS; do
			install -Dm755 "build/$p" -t "$ROOT/usr/bin/"
		done
	]],
		{ PROGRAMS = table.concat(programs, " ") }
	)
	zlicense("${pkgluadir}/files/LICENSE")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then eglinfo reports
	-- Mesa's surfaceless platform with the installed drivers, on llvmpipe.
	sh.run([[
		meson test -C build --print-errorlogs
		LIBGL_ALWAYS_SOFTWARE=1 "$ROOT/usr/bin/eglinfo" | grep -q llvmpipe
		for p in glxinfo glxgears es2_info vkgears; do
			test -x "$ROOT/usr/bin/$p"
		done
	]])
	return true
end
