local version = ZOI.VERSION or "3.5.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash is the sha512 in Arch Linux's
-- PKGBUILD. Upstream signs nothing.
local sha512 =
	"42e8b8bdc2ecaab8d33d43cab6cf6e4bfd1f23492a5f13ec4b3762b74661dc3c9625721f436fbf841909b9af3ac6dcb8080201b36592d33c2bb196f768fc307f"

-- GLFW, the library for OpenGL/Vulkan windows, contexts and input, as Arch
-- Linux builds it: one shared library with both the Wayland and X11
-- backends (it loads libwayland, libX11 and friends, libGL/libEGL and
-- Vulkan with dlopen() at run time, so only libxkbcommon and libglvnd are
-- dependencies, as Arch), and the HTML reference made with Doxygen.
-- @core/harfbuzz's GPU demo (hb-gpu) uses it.
--   main: libglfw.so.3
--   dev:  the headers, libglfw.so, the CMake and pkg-config files
--   docs: the HTML reference

metadata({
	name = "glfw",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable library for OpenGL and Vulkan windows, contexts and input",
	website = "https://www.glfw.org/",
	git = "https://github.com/glfw/glfw",
	license = "Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Camilla Löwy, Marcus Geelnard and the GLFW contributors",
		website = "https://www.glfw.org/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libglfw.so" },
		dev = {},
		docs = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libglfw.so.3" },
			hints = { dnf = "glfw", pacman = "glfw", apt = "libglfw3" },
		},
	},
	tags = { "c", "library", "opengl", "vulkan", "wayland", "x11", "graphics" },
	sources = {
		{
			url = "https://github.com/glfw/glfw/archive/" .. version .. "/glfw-" .. version .. ".tar.gz",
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
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/libxkbcommon",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vulkan-headers",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/libglvnd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxkbcommon",
					"zoi:@main/libglvnd",
				},
			},
			dev = {
				required = {
					"zoi:@main/glfw",
				},
			},
			docs = {},
		},
	},
})

local src = "glfw-" .. version
local dev_files = { "usr/include", "usr/lib/libglfw.so", "usr/lib/cmake", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DGLFW_BUILD_WAYLAND=ON",
			"-DGLFW_BUILD_X11=ON",
			"-DGLFW_BUILD_DOCS=ON",
			"-Wno-dev",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/LICENSE.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- No display here: the staged library reports both backends and
		-- initialises its null (headless) platform.
		main = [[
			test -e "$ROOT/usr/lib/libglfw.so.3"
			cat > t.c <<'EOF'
#include <GLFW/glfw3.h>
#include <string.h>
int main(void) {
	const char *v = glfwGetVersionString();
	if (!strstr(v, "Wayland") || !strstr(v, "X11"))
		return 1;
	glfwInitHint(GLFW_PLATFORM, GLFW_PLATFORM_NULL);
	if (!glfwInit())
		return 2;
	glfwTerminate();
	return 0;
}
EOF
			cc t.c -o t -I"$SRC/include" -L"$ROOT/usr/lib" -l:libglfw.so.3
			env -u DISPLAY -u WAYLAND_DISPLAY LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/GLFW/glfw3.h"
			test -f "$ROOT/usr/lib/cmake/glfw3/glfw3Config.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion glfw3)" = "$VER"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/html/index.html >/dev/null]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
