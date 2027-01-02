local version = ZOI.VERSION or "1.47"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag (the hash matches Alpine Linux's
-- APKBUILD) and of RenderDoc's modified SWIG, which builds the Python
-- bindings (Fedora's sources file, SHA512). Upstream signs the tag archive,
-- but Baldur Karlsson's key (1B039DB9A4718A2D699DE031AC612C3120C34695) is
-- bound only with SHA-1, which Zoi rejects: pinned by hash.
local sha512 =
	"237d8676cf7c172629f58ab8dd6df4b21aa0ae22d43a386a07295cb8789d801711850551bfa21d954905cda59b7edd63fee7f63b09ddbc83a1bb1fb73529d7b7"
local swig = "swig-modified-7.tar.gz"
local swig_sha512 =
	"5285a65924c069cfb9f73104ad8a95251badac4001293a1757b97ebead5953730c03289159741f82da4c5afe4f61f7c826b105eaf82df044ed2fa21810242c86"

-- As Arch Linux builds it: the capture library (OpenGL, OpenGL ES/EGL and
-- Vulkan, for Xlib and XCB windows), its implicit Vulkan layer in
-- /etc/vulkan/implicit_layer.d, renderdoccmd and the qrenderdoc UI (Qt 5,
-- as Arch Linux and Fedora build it, with the embedded Python 3 and its
-- bindings, generated with RenderDoc's SWIG, which the build compiles
-- against PCRE), a stable release build, without LTO (Arch Linux: RenderDoc
-- crashes when built with it). The experimental Wayland support stays off,
-- as upstream's default and Arch Linux. Upstream has no test suite to run:
-- test() checks the staged command and library.
-- Split as Fedora splits it, so Qt 6 can take the in-application API
-- header without the rest:
--   main: the library, the Vulkan layer, the commands, desktop file,
--         MIME type and thumbnailer
--   dev:  renderdoc_app.h (Qt's QGraphicsFrameCapture,
--         @main/kde/qt6/base, builds with it)

metadata({
	name = "renderdoc",
	repo = "main",
	version = version,
	revision = "1",
	-- Without the registry's flags for link-time optimisation.
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "OpenGL and Vulkan graphics debugger",
	long_description = [[
RenderDoc is a debugger for developers of graphics software. It captures single frames of a program that uses Vulkan, OpenGL or OpenGL ES.

- Goes through every draw call of the frame
- Shows textures, buffers and meshes
- Shows the state of the graphics pipeline
- Shows shaders, and lets them be edited and tried

In this package, programs have to use X11 or Xwayland to be captured; Wayland windows are not supported.
]],
	screenshots = {
		{ url = "https://renderdoc.org/fp/screen1.jpg", caption = "The textures of a captured frame" },
		{ url = "https://renderdoc.org/fp/screen2.png", caption = "The history of a pixel, and debugging a shader" },
		{ url = "https://renderdoc.org/fp/screen3.png", caption = "The mesh viewer" },
		{ url = "https://renderdoc.org/fp/screen4.png", caption = "The state of the graphics pipeline" },
	},
	categories = { "develop" },
	website = "https://renderdoc.org/",
	git = "https://github.com/baldurk/renderdoc",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Baldur Karlsson and the RenderDoc contributors",
		website = "https://renderdoc.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "qrenderdoc", "renderdoccmd" },
		dev = {},
	},
	sub_provides = {
		main = { "librenderdoc.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- The capture library, the Qt UI and the generated Python bindings.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "renderdoccmd", "qrenderdoc" },
			hints = { dnf = "renderdoc", pacman = "renderdoc", apt = "renderdoc" },
		},
		dev = {
			files = { "/usr/include/renderdoc_app.h" },
			hints = { dnf = "renderdoc-devel", pacman = "renderdoc" },
		},
	},
	tags = { "c++", "graphics", "debugger", "vulkan", "opengl", "gui", "cli" },
	sources = {
		{
			url = "https://github.com/baldurk/renderdoc/archive/v" .. version .. "/renderdoc-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/baldurk/swig/archive/renderdoc-modified-7/" .. swig,
			sha512 = swig_sha512,
			extract = false,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/bison",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/harfbuzz",
					"zoi:@core/make",
					"zoi:@core/ninja",
					"zoi:@core/pcre",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/xcb-util-keysyms:dev",
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/kde/qt5/svg:dev",
					"zoi:@main/kde/qt5/x11extras:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/python",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/xcb-util-keysyms",
					"zoi:@main/kde/qt5/base",
					"zoi:@main/kde/qt5/svg",
					"zoi:@main/kde/qt5/x11extras",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
				},
			},
			dev = {
				required = {
					"zoi:@main/renderdoc",
				},
			},
		},
	},
})

local src = "renderdoc-" .. version
local dev_files = { "usr/include" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=Release",
			"-DBUILD_VERSION_STABLE=ON",
			"-DBUILD_VERSION_DIST_NAME=Zoi",
			"-DBUILD_VERSION_DIST_VER=" .. version,
			"-DBUILD_VERSION_DIST_CONTACT=https://gitlab.com/zillowe/zillwen/zusty/zoidberg",
			-- The SWIG tarball, unpacked and built by RenderDoc's CMake.
			"-DRENDERDOC_SWIG_PACKAGE=" .. BUILD_DIR .. "/" .. swig,
			"-DVULKAN_LAYER_FOLDER=/etc/vulkan/implicit_layer.d",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged renderdoccmd reports the release; the Vulkan layer
		-- names the installed library; qrenderdoc links Qt 5 and Python.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/renderdoccmd" version | grep -q "v$VER"
			test -e "$ROOT/usr/lib/librenderdoc.so"
			nm -D "$ROOT/usr/lib/librenderdoc.so" | grep -q ' T RENDERDOC_GetAPI$'
			grep -q 'librenderdoc.so' "$ROOT/etc/vulkan/implicit_layer.d/renderdoc_capture.json"
			q="$ROOT/usr/bin/qrenderdoc"
			readelf -d "$q" | grep -q 'libQt5Widgets'
			readelf -d "$q" | grep -q 'libpython3'
			test -f "$ROOT/usr/share/applications/renderdoc.desktop"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			grep -q 'eRENDERDOC_API_Version_1_6_0' "$ROOT/usr/include/renderdoc_app.h"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
