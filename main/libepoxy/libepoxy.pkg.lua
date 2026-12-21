local version = ZOI.VERSION or "1.5.10"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the 1.5.10 tag, pinned by hash; it matches Alpine
-- Linux's APKBUILD (sha512). Arch Linux builds the signed tag's commit
-- from git.
local sha512 =
	"6786f31c6e2865e68a90eb912900a86bf56fd3df4d78a477356886ac3b6ef52ac887b9c7a77aa027525f868ae9e88b12e5927ba56069c2e115acd631fca3abee"

-- As Arch Linux: libepoxy with GLX, EGL and X11 support, through
-- @main/libglvnd, and the Doxygen API documentation (with Graphviz's
-- graphs) in the docs sub-package, as Arch's libepoxy-docs. Upstream's tests
-- open GLX and EGL displays on Xvfb (Mesa's software renderer), as Arch
-- Linux's check(); test() also checks the staged library without a
-- display.

-- First build: while true, the tests go without @main/xorg/xvfb (the X
-- server needs this package through glamor, a cycle among packages never
-- published before): upstream's tests run without a display, and those
-- that need one skip themselves (exit 77). The dependencies only the full
-- build has are wrapped in full_build_only(...), last in their lists. Set
-- false after the first publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "libepoxy",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Library handling OpenGL function pointer management",
	website = "https://github.com/anholt/libepoxy",
	git = "https://github.com/anholt/libepoxy",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Eric Anholt and the libepoxy contributors",
		website = "https://github.com/anholt/libepoxy",
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		docs = {},
	},
	sub_provides = {
		main = { "libepoxy.so" },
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
			libs = { "libepoxy.so.0" },
			hints = { dnf = "libepoxy", pacman = "libepoxy", apt = "libepoxy0" },
		},
	},
	tags = { "c", "library", "opengl", "egl", "graphics" },
	sources = {
		{
			url = "https://github.com/anholt/libepoxy/archive/refs/tags/" .. version .. ".tar.gz",
			name = "libepoxy-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/graphviz",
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
					"zoi:@core/xorg/libx11",
					"zoi:@main/libglvnd",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			-- upstream's tests' display and GL drivers (Arch Linux's checkdepends)
			"zoi:@main/mesa",
			full_build_only("zoi:@main/xorg/xvfb"),
		},
	},
})

local src = "libepoxy-" .. version

local doc_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddocs=true",
			"-Dglx=yes",
			"-Degl=yes",
			"-Dx11=true",
			"-Dtests=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(doc_files)
	elseif sub == "docs" then
		files.keep(doc_files)
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[
			test -s "$ROOT/usr/share/doc/epoxy/html/index.html"
			# Graphviz's include graphs (and their legend).
			find "$ROOT/usr/share/doc/epoxy/html" -name '*__incl.*' -o -name 'graph_legend*' | grep -q .
		]])
		return true
	end
	-- Upstream's tests, as Arch Linux's check() (no Xvfb on the first
	-- build: the GLX and EGL ones skip without a display).
	sh.run(
		[[
		if [ "$FIRST_BUILD" = 0 ]; then
			xvfb-run -a -s '-nolisten local' meson test -C build --print-errorlogs
		else
			meson test -C build --print-errorlogs
		fi
	]],
		{ FIRST_BUILD = first_build and "1" or "0" }
	)
	-- A program linked against the staged library asks EGL's client
	-- extensions through epoxy (libglvnd answers them without a driver).
	sh.run(
		[[
		w="$(mktemp -d "$PWD/libepoxy-test.XXXXXX")"
		cat > "$w/t.c" <<'EOF'
#include <epoxy/egl.h>
int main(void) {
	return !epoxy_has_egl_extension(EGL_NO_DISPLAY, "EGL_EXT_platform_base");
}
EOF
		export PKG_CONFIG_PATH="$ROOT/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$ROOT"
		test "$(pkg-config --modversion epoxy)" = "$VER"
		cc "$w/t.c" -o "$w/t" $(pkg-config --cflags --libs epoxy)
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
		test "$(pkg-config --variable=epoxy_has_glx epoxy)" = 1
		test "$(pkg-config --variable=epoxy_has_egl epoxy)" = 1
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
