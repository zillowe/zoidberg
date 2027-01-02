local version = ZOI.VERSION or "0.16.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux downloads it; the hash
-- is the one Arch Linux's PKGBUILD lists (sha512). Upstream does not sign
-- it.
local sha512 =
	"071d00eab861a18a05664e5a2e81beb332df06fb40feeba72b64e3f70c1e0772e2556f8ae5677e2340a5417fc6109ef450bcb67e74f5529d3984d4a7c10b433e"

-- Access to USB and Bluetooth HID devices (game controllers for libmanette
-- and so WebKitGTK's Gamepad API, SDL, security keys), built as Arch Linux's
-- hidapi with CMake: both backends, hidraw (libudev) and libusb. Split into
-- main (the libraries) and dev (headers, .so links, pkg-config and CMake
-- files).

metadata({
	name = "hidapi",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for communicating with USB and Bluetooth HID devices",
	website = "https://github.com/libusb/hidapi",
	git = "https://github.com/libusb/hidapi",
	license = "GPL-3.0-only OR BSD-3-Clause OR HIDAPI",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alan Ott, Ihor Dutchak and the HIDAPI contributors",
		website = "https://github.com/libusb/hidapi",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libhidapi-hidraw.so", "libhidapi-libusb.so" },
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
			libs = { "libhidapi-hidraw.so.0", "libhidapi-libusb.so.0" },
			hints = { dnf = "hidapi", pacman = "hidapi", apt = "libhidapi-hidraw0" },
		},
	},
	tags = { "c", "library", "usb", "bluetooth", "hid" },
	sources = {
		{
			url = "https://github.com/libusb/hidapi/archive/hidapi-" .. version .. ".tar.gz",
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
					"zoi:@core/libusb",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd:libs",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/systemd:libs",
				},
				optional = {
					"zoi:@core/libusb:for libhidapi-libusb",
				},
			},
			dev = {
				required = {
					"zoi:@main/hidapi",
				},
			},
		},
	},
})

local src = "hidapi-hidapi-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libhidapi-hidraw.so",
	"usr/lib/libhidapi-libusb.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build")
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

	zlicense(src .. "/LICENSE.txt")
	zlicense(src .. "/LICENSE-bsd.txt")
	zlicense(src .. "/LICENSE-gpl3.txt")
	zlicense(src .. "/LICENSE-orig.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged hidraw backend initialises and enumerates (no devices
		-- are needed) and reports the packaged version; the libusb backend
		-- (which needs USB device access to initialise) exports the API.
		main = [[
			cat > hid-test.c <<'EOF'
#include <hidapi.h>
#include <string.h>
int main(void) {
	if (hid_init() != 0) return 1;
	struct hid_device_info *d = hid_enumerate(0, 0);
	hid_free_enumeration(d);
	if (strcmp(hid_version_str(), VER) != 0) return 2;
	return hid_exit();
}
EOF
			cc -o hid-test hid-test.c -DVER="\"$VER\"" -I"$SRC/hidapi" \
				"$ROOT/usr/lib/libhidapi-hidraw.so.0"
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./hid-test
			nm -D --defined-only "$ROOT/usr/lib/libhidapi-libusb.so.0" | grep -q ' hid_open_path$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/hidapi/hidapi.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion hidapi-hidraw)" = "$VER"
			test -d "$ROOT/usr/lib/cmake/hidapi"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
