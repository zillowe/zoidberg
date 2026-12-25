local version = ZOI.VERSION or "2.2.7"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file. Arch
-- Linux builds the git tag. Upstream publishes no signature.
local sha512 =
	"0d0b1861612f7c69753af7109ef226ea4e550353222e02663dfaac3fa8f456b94c2dd2579cac840047a42bac97692da436f10be3def1fa29109de05c1e871257"

-- As Arch Linux builds it (FireWire through libraw1394, USB cameras through
-- libusb), without the SDL and XVideo example programs and the Doxygen
-- HTML reference. Arch builds the examples but installs none of them (they
-- are noinst programs; only their manual pages ship), and they need SDL
-- 1.2's sdl-config (Arch's sdl12-compat), which @core/sdl2-compat does not
-- provide. main has libdc1394 and the
-- dc1394_reset_bus tool; dev the headers, .so link and pkg-config file.

metadata({
	name = "libdc1394",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to control IIDC (IEEE 1394 and USB) digital cameras",
	website = "https://damien.douxchamps.net/ieee1394/libdc1394/",
	git = "https://sourceforge.net/p/libdc1394/code/",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Damien Douxchamps and the libdc1394 developers",
		website = "https://damien.douxchamps.net/ieee1394/libdc1394/",
	},
	-- main: libdc1394.so.26 and dc1394_reset_bus
	-- dev: the headers, libdc1394.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "dc1394_reset_bus" },
		dev = {},
	},
	sub_provides = {
		main = { "libdc1394.so" },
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
			libs = { "libdc1394.so.26" },
			hints = { dnf = "libdc1394", pacman = "libdc1394", apt = "libdc1394-25" },
		},
	},
	tags = {
		"c",
		"library",
		"video",
		"camera",
		"firewire",
	},
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/libdc1394/libdc1394-" .. version .. ".tar.gz",
				"https://src.fedoraproject.org/repo/pkgs/libdc1394/libdc1394-"
					.. version
					.. ".tar.gz/sha512/"
					.. sha512
					.. "/libdc1394-"
					.. version
					.. ".tar.gz",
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
					"zoi:@core/libraw1394:dev",
					"zoi:@core/libusb",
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
					"zoi:@core/glibc",
					"zoi:@core/libraw1394",
					"zoi:@core/libusb",
				},
			},
			dev = {
				required = {
					"zoi:@main/libdc1394",
				},
			},
		},
	},
})

local src = "libdc1394-" .. version
local dev_files = { "usr/include", "usr/lib/libdc1394.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-examples",
			"--disable-sdltest",
			"--disable-doxygen-doc",
			"--disable-static",
		})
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

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- No upstream tests (they need a camera): a program using the library's
	-- context API links against the staged library.
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libdc1394.so.26"
			cat > t.c <<'EOF'
#include <dc1394/dc1394.h>
int main(void) {
	dc1394_t *d = dc1394_new();
	if (!d) return 1;
	dc1394_free(d);
	return 0;
}
EOF
			cc t.c -o t -I"$SRC" -L"$ROOT/usr/lib" -l:libdc1394.so.26
			rm t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/dc1394/dc1394.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libdc1394-2)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
