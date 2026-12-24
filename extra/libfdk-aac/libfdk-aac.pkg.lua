local version = ZOI.VERSION or "3.0.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball from the opencore-amr project on SourceForge, pinned
-- by the sha256 in FreeBSD's ports tree (audio/fdk-aac distinfo); nobody
-- publishes a sha512 for it, and upstream signs nothing. Arch Linux builds
-- the v3.0.0 git tag instead.
local sha256 = "70b95857b958fb8f794489307a87845dde4cc1fcea060f3f29f40e4b2fe16c82"

-- In extra, not main: the Fraunhofer FDK AAC licence allows redistribution
-- in source and binary form, but it grants no patent licence and is not a
-- free software licence (the FSF lists it as non-free; Fedora ships only
-- the stripped fdk-aac-free). Arch Linux, FreeBSD and Void Linux ship it in
-- their official repositories, so the built library is published as usual.
-- Nothing in core or main links it: @extra/pipewire-aac (PipeWire's
-- Bluetooth AAC codec) is the package that does.
--
-- As Arch Linux builds it (the library only, no static archive), from the
-- release tarball, which ships configure, so autogen.sh is not run. main has
-- libfdk-aac.so.2; dev the headers, .so link and pkg-config file.

metadata({
	name = "libfdk-aac",
	repo = "extra",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fraunhofer FDK AAC codec library",
	website = "https://sourceforge.net/projects/opencore-amr/",
	git = "https://github.com/mstorsjo/fdk-aac",
	license = "FDK-AAC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Fraunhofer IIS",
		website = "https://www.iis.fraunhofer.de/en/ff/amm/impl.html",
	},
	-- main: libfdk-aac.so.2
	-- dev: the headers, libfdk-aac.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_provides = {
		main = { "libfdk-aac.so" },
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
			libs = { "libfdk-aac.so.2" },
			hints = { dnf = "fdk-aac", pacman = "libfdk-aac", apt = "libfdk-aac2" },
		},
	},
	tags = {
		"c++",
		"library",
		"audio",
		"codec",
		"aac",
	},
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/sourceforge/opencore-amr/fdk-aac-" .. version .. ".tar.gz",
				"https://ftp.osuosl.org/pub/blfs/conglomeration/fdk-aac/fdk-aac-" .. version .. ".tar.gz",
			},
			sha256 = sha256,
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
					"zoi:@core/pkgconf",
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
				},
			},
			dev = {
				required = {
					"zoi:@extra/libfdk-aac",
				},
			},
		},
	},
})

local src = "fdk-aac-" .. version
local dev_files = { "usr/include", "usr/lib/libfdk-aac.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/NOTICE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library exports the encoder and decoder entry points,
		-- and a program built against it (with the source tree's copies of
		-- the headers, which dev stages) opens an AAC-LC encoder.
		main = [[
			lib="$(ls "$ROOT"/usr/lib/libfdk-aac.so.2.* | head -1)"
			test -e "$ROOT/usr/lib/libfdk-aac.so.2"
			nm -D --defined-only "$lib" | grep -q ' aacEncOpen$'
			nm -D --defined-only "$lib" | grep -q ' aacDecoder_Open$'
			w="$(mktemp -d "$PWD/fdk-test.XXXXXX")"
			cat > "$w/t.c" <<'C'
#include "aacenc_lib.h"
int main(void) {
	HANDLE_AACENCODER h;
	if (aacEncOpen(&h, 0, 2) != AACENC_OK) return 1;
	if (aacEncoder_SetParam(h, AACENC_AOT, 2) != AACENC_OK) return 2;
	aacEncClose(&h);
	return 0;
}
C
			gcc -I"$SRC/cpp/libAACenc/include" -I"$SRC/cpp/libSYS/include" -o "$w/t" "$w/t.c" "$lib"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/fdk-aac/aacenc_lib.h"
			test -f "$ROOT/usr/include/fdk-aac/aacdecoder_lib.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" fdk-aac
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
