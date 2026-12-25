local version = ZOI.VERSION or "0.16.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Codeberg's archive of the 0.16.4 tag. Codeberg compresses it differently
-- since Arch Linux and Fedora pinned it (056b7e00...); the tar inside is
-- identical to the one in Fedora's copy. Upstream signs nothing.
local sha512 =
	"7ea09cc9a2047799d3f8a0dceebc9822ea1625f045c637a65dfa85364b17556b5dccb8b6cc9a8991e45f2b8d35d2b4f0fd084144afb40738d99bc0a60479223c"

-- libid3tag, the ID3 tag library of the MAD project, from the Tenacity
-- team's maintained fork (CMake, with its gperf-generated tables), as Arch
-- Linux builds it. @main/sox reads MP3 files' tags with it. Split:
--   main: libid3tag.so.0
--   dev:  id3tag.h, the .so link, pkg-config file and CMake package

metadata({
	name = "libid3tag",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "ID3 tag manipulation library",
	website = "https://codeberg.org/tenacityteam/libid3tag",
	git = "https://codeberg.org/tenacityteam/libid3tag",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Robert Leslie (Underbit Technologies) and the Tenacity team",
		website = "https://codeberg.org/tenacityteam/libid3tag",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libid3tag.so" },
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
			libs = { "libid3tag.so.0" },
			hints = { dnf = "libid3tag", pacman = "libid3tag", apt = "libid3tag0" },
		},
	},
	tags = { "c", "library", "audio", "mp3", "metadata" },
	sources = {
		{
			url = "https://codeberg.org/tenacityteam/libid3tag/archive/" .. version .. ".tar.gz",
			name = "libid3tag-" .. version .. ".tar.gz",
			sha512 = sha512,
			-- Codeberg names the top directory after the repository
			extract = "id3tag-src",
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
					"zoi:@core/gperf",
					"zoi:@core/ninja",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/libid3tag",
				},
			},
		},
	},
})

local src = "libid3tag-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			mv id3tag-src/*/ "$SRC"
			rmdir id3tag-src
		]],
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
		files.keep({ "usr/lib/libid3tag.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libid3tag.so", "usr/lib/pkgconfig", "usr/lib/cmake" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libid3tag.so.0"
			readelf -d "$ROOT/usr/lib/libid3tag.so.0" | grep -q 'NEEDED.*\[libz\.so'
		]],
		-- A tag with a title is rendered to ID3v2 and parsed back through
		-- the staged header and the built library.
		dev = [[
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion id3tag)" = "$VER"
			w="$(mktemp -d "$PWD/id3tag-test.XXXXXX")"
			cat > "$w/t.c" <<'EOF'
#include <string.h>
#include <stdlib.h>
#include <id3tag.h>
int main(void)
{
	struct id3_tag *tag = id3_tag_new(), *back;
	struct id3_frame *frame = id3_frame_new(ID3_FRAME_TITLE);
	const id3_ucs4_t *title;
	id3_ucs4_t *text = id3_latin1_ucs4duplicate((const id3_latin1_t *)"Zoi");
	id3_length_t len;
	id3_byte_t *buf;
	id3_utf8_t *utf8;
	if (!tag || !frame || id3_field_setstrings(id3_frame_field(frame, 1), 1, &text) != 0)
		return 1;
	id3_tag_attachframe(tag, frame);
	len = id3_tag_render(tag, NULL);
	buf = malloc(len);
	if (!buf || id3_tag_render(tag, buf) != len)
		return 2;
	back = id3_tag_parse(buf, len);
	if (!back || !(frame = id3_tag_findframe(back, ID3_FRAME_TITLE, 0)))
		return 3;
	title = id3_field_getstrings(id3_frame_field(frame, 1), 0);
	utf8 = id3_ucs4_utf8duplicate(title);
	return strcmp((const char *)utf8, "Zoi") != 0;
}
EOF
			cc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$PWD/build" -lid3tag
			LD_LIBRARY_PATH="$PWD/build" "$w/t"
			rm -rf "$w"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
