local version = ZOI.VERSION or "0.0.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Debian's repackaged release tarball (upstream's 0.0.6 without the
-- non-free ITU test vectors); the hash matches Alpine Linux's sha512sums.
-- Arch Linux builds the 3.1.2 git tag of the FreeSWITCH fork, for which no
-- tarball hash is published; 0.0.6 is the release Fedora, Debian, Gentoo
-- and Alpine ship, and has everything PipeWire (packet loss concealment)
-- and GStreamer's spandsp plugin use.
local sha512 =
	"f64765f849b38a20f1793b4792361e51b9c37d58701f72c46652f1512a3d15616ec8b5ad5833d68b6b7a6290bb3ae948ec22248cc3ff767cb8875a02ae0be8ef"

-- As Alpine Linux builds it (Arch Linux's configure options, without the
-- Doxygen API documentation). main has libspandsp; dev the headers, .so
-- link and pkg-config file.

metadata({
	name = "spandsp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Telephony DSP library: modems, fax, tone generation and detection, codecs and packet loss concealment",
	website = "https://www.soft-switch.org/",
	git = "https://github.com/freeswitch/spandsp",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steve Underwood",
		website = "https://www.soft-switch.org/",
	},
	-- main: libspandsp.so.2
	-- dev: the headers, libspandsp.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libspandsp.so" },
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
			libs = { "libspandsp.so.2" },
			hints = { dnf = "spandsp", apt = "libspandsp2t64" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"dsp",
		"telephony",
	},
	sources = {
		{
			url = "https://deb.debian.org/debian/pool/main/s/spandsp/spandsp_" .. version .. "+dfsg.orig.tar.xz",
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
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libtiff:dev",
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
					"zoi:@core/libtiff",
				},
			},
			dev = {
				required = {
					"zoi:@core/libtiff:dev",
					"zoi:@main/spandsp",
				},
			},
		},
	},
})

local src = "spandsp-" .. version .. "+dfsg"
local dev_files = { "usr/include", "usr/lib/libspandsp.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- As Alpine Linux: the install is not parallel-safe.
	autotools.install(src, { "-j1" })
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
	-- Upstream's tests need the ITU test vectors Debian removes: a program
	-- using the packet loss concealment PipeWire uses, built against the
	-- sources' headers and the staged library.
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libspandsp.so.2"
			cat > t.c <<'EOF'
#include <stdint.h>
#include <spandsp.h>
int main(void) {
	plc_state_t *s = plc_init(NULL);
	int16_t buf[160] = {0};
	plc_rx(s, buf, 160);
	return plc_fillin(s, buf, 160) == 160 ? 0 : 1;
}
EOF
			cc t.c -o t -I"$SRC/src" -L"$ROOT/usr/lib" -l:libspandsp.so.2 -lm
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/spandsp.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion spandsp)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
