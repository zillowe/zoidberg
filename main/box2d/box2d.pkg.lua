local version = ZOI.VERSION or "3.2.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums (GitHub's archive of the tag).
-- Upstream publishes no signature.
local sha512 =
	"874bde300e7e33e950152f1d86cb4e2989cd7e30b2d89ac29d9596d9251b514972285eaba19b2d2941870f6d0e446265bf22e4d2a6df287f2c9807e0a82c8ed1"

-- The 2D rigid body physics engine, as Arch Linux builds it: a shared
-- library, the headers copied in as Arch does. Arch's build also
-- configures the samples application, which downloads its own
-- dependencies (imgui, glfw, ...) with CMake's FetchContent: not built
-- here (no network in builds); upstream's unit tests are built and run
-- instead.
--
-- LibreOffice (its Impress slide physics) keeps building its bundled
-- Box2D, as Arch's does: its configure only knows how to use a system
-- Box2D 2.x (box2d 3 has a new C API); this package is for other users.
--
-- main: libbox2d
-- dev:  the headers, .so link, pkg-config file and CMake package

metadata({
	name = "box2d",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "2D rigid body physics engine for games",
	website = "https://box2d.org/",
	git = "https://github.com/erincatto/box2d",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Erin Catto",
		website = "https://box2d.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libbox2d.so" },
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
			libs = { "libbox2d.so.3" },
			hints = { dnf = "box2d", pacman = "box2d", apt = "libbox2d3" },
		},
	},
	tags = { "c", "library", "physics", "games" },
	sources = {
		{
			url = "https://github.com/erincatto/box2d/archive/v" .. version .. ".tar.gz",
			name = "box2d-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/box2d",
				},
			},
		},
	},
})

local src = "box2d-" .. version
local dev_files = { "usr/include", "usr/lib/libbox2d.so", "usr/lib/pkgconfig", "usr/lib/cmake" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DBOX2D_SAMPLES=OFF",
			"-DBOX2D_BENCHMARKS=OFF",
			"-DBOX2D_DOCS=OFF",
			"-DBOX2D_UNIT_TESTS=OFF",
		})
		cmake.build("build")
		-- Upstream builds its unit tests only with the static library: they
		-- test internal functions.
		cmake.configure(src, "build-test", {
			"-DBUILD_SHARED_LIBS=OFF",
			"-DBOX2D_SAMPLES=OFF",
			"-DBOX2D_BENCHMARKS=OFF",
			"-DBOX2D_DOCS=OFF",
			"-DBOX2D_UNIT_TESTS=ON",
		})
		cmake.build("build-test")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- As Arch Linux: the public headers copied in.
	sh.run([[cp -r "$SRC/include" "$ROOT/usr/"]], { SRC = src })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's unit tests (the test program of the static build), then
		-- a program dropping a box onto the ground with the staged library.
		main = [[
			build-test/bin/test
			cat > box2d-test.c <<'C'
#include <box2d/box2d.h>
#include <stdio.h>
int main(void)
{
	b2WorldDef wd = b2DefaultWorldDef();
	wd.gravity = (b2Vec2){0.0f, -10.0f};
	b2WorldId world = b2CreateWorld(&wd);
	b2BodyDef bd = b2DefaultBodyDef();
	bd.type = b2_dynamicBody;
	bd.position = (b2Vec2){0.0f, 4.0f};
	b2BodyId body = b2CreateBody(world, &bd);
	b2Polygon box = b2MakeBox(1.0f, 1.0f);
	b2ShapeDef sd = b2DefaultShapeDef();
	b2CreatePolygonShape(body, &sd, &box);
	for (int i = 0; i < 60; ++i)
		b2World_Step(world, 1.0f / 60.0f, 4);
	b2Vec2 p = b2Body_GetPosition(body);
	printf("%f\n", p.y);
	b2DestroyWorld(world);
	return p.y < 4.0f ? 0 : 1;
}
C
			gcc -I"$SRC/include" box2d-test.c -o box2d-test -L"$ROOT/usr/lib" -l:libbox2d.so.3 -lm
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./box2d-test
			rm -f box2d-test box2d-test.c
		]],
		dev = [[
			test -f "$ROOT/usr/include/box2d/box2d.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion box2d)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
