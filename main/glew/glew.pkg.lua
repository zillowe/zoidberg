local version = ZOI.VERSION or "2.3.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The SourceForge release tarball; the hash matches Alpine Linux's
-- APKBUILD (sha512; Arch Linux pins it by sha256). Upstream signs nothing.
local sha512 =
	"cb4caecf32ec0f180c2691dc7769ffc99571c64f259a2663a2b80e788f1c2fd5362c59e0caaeefed6fb78a4070366d244666a657358049b09071b59fae2377e0"

-- GLEW, the OpenGL Extension Wrangler, as Arch Linux builds it (upstream's
-- Makefile, GLX flavour, with Arch's two patches: /usr and /usr/lib paths,
-- and LDFLAGS honoured; patches/, matching its sha256sums): the shared and
-- static libraries and the glewinfo and visualinfo tools. @core/harfbuzz's
-- GPU demo (hb-gpu) uses it.
--   main: libGLEW.so.2.3, glewinfo, visualinfo
--   dev:  the headers, libGLEW.so, libGLEW.a and the pkg-config file

metadata({
	name = "glew",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The OpenGL Extension Wrangler Library",
	website = "https://glew.sourceforge.net/",
	git = "https://github.com/nigels-com/glew",
	-- Modified BSD, with the Mesa (MIT) and Khronos (MIT) parts.
	license = "BSD-3-Clause AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Milan Ikits, Marcelo Magallon, Nigel Stewart and the GLEW contributors",
		website = "https://glew.sourceforge.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "glewinfo", "visualinfo" },
		dev = {},
	},
	sub_provides = {
		main = { "libGLEW.so" },
		dev = {},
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
			libs = { "libGLEW.so.2.3" },
			hints = { dnf = "glew", pacman = "glew", apt = "libglew2.2" },
		},
	},
	tags = { "c", "library", "cli", "opengl", "graphics" },
	sources = {
		{
			-- The same file; SourceForge sometimes sends another one instead.
			url = {
				"https://github.com/nigels-com/glew/releases/download/glew-" .. version .. "/glew-" .. version .. ".tgz",
				"https://downloads.sourceforge.net/glew/glew-" .. version .. ".tgz",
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
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/glu",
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
					"zoi:@main/glu",
					"zoi:@main/libglvnd",
				},
			},
			dev = {
				required = {
					"zoi:@main/glew",
					-- glew.pc requires glu (and x11 through it)
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/glu",
				},
			},
		},
	},
})

local src = "glew-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libGLEW.so",
	"usr/lib/libGLEW.a",
	"usr/lib/pkgconfig",
}

function prepare()
	-- Arch Linux's prepare().
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/glew-2.3.0-install.patch"
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/glew-ldflags.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC" -j"$(nproc)" STRIP=]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[make -C "$SRC" install.all DESTDIR="$ROOT"]], { SRC = src })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- No display here: the staged library exports its entry points and
		-- reports its version; the tools link it.
		main = [[
			test -e "$ROOT/usr/lib/libGLEW.so.2.3"
			readelf -d "$ROOT/usr/lib/libGLEW.so.2.3" | grep -qF '[libGL.so.1]'
			readelf -d "$ROOT/usr/bin/glewinfo" | grep -qF '[libGLEW.so.2.3]'
			cat > t.c <<'EOF'
#include <GL/glew.h>
#include <string.h>
int main(void) {
	return strcmp((const char *) glewGetString(GLEW_VERSION), VERSION) == 0 ? 0 : 1;
}
EOF
			cc -DVERSION="\"$VER\"" t.c -o t -I"$SRC/include" -L"$ROOT/usr/lib" -l:libGLEW.so.2.3
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/GL/glew.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion glew)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
