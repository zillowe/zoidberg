local version = ZOI.VERSION or "0.16.5"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Codeberg's tag archive; the hash matches Fedora's sources file (SHA512).
-- Upstream does not sign releases.
local sha512 =
	"4ea1e65970e73d3bcccf3f2a57d89ac583815b4a4a2348c60018c766b4b2a7201a45df182332c0f5b7117baa033830943624afec0b5d1f051452d2c279b6be1a"

-- libmad, the MPEG audio (MP1, MP2, MP3) decoder, from the Tenacity team's
-- maintained fork, as Arch Linux builds it (CMake, the shared library only:
-- the static library's target is not installed). K3b's MP3 decoder plugin
-- uses it. Upstream has no tests; test() decodes nothing but links and
-- queries the staged library.
--   main: the library
--   dev:  the header, the .so link, the pkg-config file and the CMake package

metadata({
	name = "libmad",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A high-quality MPEG audio decoder",
	website = "https://codeberg.org/tenacityteam/libmad",
	git = "https://codeberg.org/tenacityteam/libmad",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Underbit Technologies and the Tenacity team",
		website = "https://codeberg.org/tenacityteam/libmad",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libmad.so" },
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
			libs = { "libmad.so.0" },
			hints = { dnf = "libmad", pacman = "libmad", apt = "libmad0" },
		},
	},
	tags = { "c", "library", "audio", "codec", "mp3" },
	sources = {
		{
			url = "https://codeberg.org/tenacityteam/libmad/archive/" .. version .. ".tar.gz",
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
					"zoi:@core/sed",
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
					"zoi:@main/libmad",
				},
			},
		},
	},
})

-- Codeberg's archive unpacks into the repository's name.
local src = "libmad"
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/libmad.so",
}

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: install only the shared library's target.
		sh.run(
			[[sed -i 's/install(TARGETS ${ALL_MAD_TARGETS}/install(TARGETS mad/' "$SRC/CMakeLists.txt"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {})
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

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A program linked against the build tree's library, run with the
		-- staged one.
		main = [[
			test -e "$ROOT/usr/lib/libmad.so.0"
			printf '#include <mad.h>\n#include <string.h>\nint main(void) { struct mad_stream s; mad_stream_init(&s); mad_stream_finish(&s); return strstr(mad_version, "MPEG") == NULL; }\n' > t.c
			cc -I"$SRC" -Ibuild t.c -Lbuild -lmad -o t
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t t.c
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/mad.h"
			test -L "$ROOT/usr/lib/libmad.so"
			test -f "$ROOT/usr/lib/cmake/mad/madConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion mad)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
