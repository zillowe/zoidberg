local version = ZOI.VERSION or "2.2.2"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v2.2 tag; the hash matches Fedora's sources file
-- (sha512). Upstream signs nothing.
local sha512 =
	"ef864096ac8f6fd9d36bb86d8df7c3e4a5432a95d066cb097c0e5f4d7eaf64bc828c790a4e3e9a3c66cbe80cfabebcb69cef61c618770733ee0bdb00b37f8c0d"

-- libipt, Intel's Processor Trace decoder library: GDB (@core/gdb) uses
-- it for `record btrace pt`, instruction and function-call history from
-- the CPU's own trace. Built as Fedora builds it (Arch Linux does not
-- package it), with Fedora's patch (patches/) for CMake 4 and upstream's
-- unit tests (ptunit) and manual pages (MAN, rendered with @main/pandoc),
-- but without DEVBUILD's -Werror (new GCC warnings would break the build
-- for nothing). The decoder is portable C: it decodes traces recorded on
-- Intel CPUs on any machine.

metadata({
	name = "libipt",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Intel Processor Trace decoder library",
	website = "https://github.com/intel/libipt",
	git = "https://github.com/intel/libipt",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation",
		website = "https://github.com/intel/libipt",
	},
	provides = { "libipt.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libipt.so.2" },
		hints = { dnf = "libipt", apt = "libipt2" },
	},
	tags = { "c", "library", "tracing", "debugging", "intel" },
	sources = {
		{
			url = "https://github.com/intel/libipt/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "libipt-" .. version .. ".tar.gz",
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
					"zoi:@core/patch",
					"zoi:@core/tar",
					-- The manual pages (MAN), as Fedora.
					"zoi:@main/pandoc",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "libipt-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/libipt-cmake40-compat.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DPTUNIT=ON", "-DMAN=ON" })
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README")
	zdoc(src .. "/doc/howto_libipt.md")
end

function test()
	-- Upstream's unit tests (ctest, as Fedora's check()), then a program
	-- built against the staged library that reads its version and
	-- decodes an empty buffer (the decoder must report no sync point).
	cmake.test("build")
	sh.run(
		[[
		test -e "$ROOT/usr/lib/libipt.so.2"
		test -f "$ROOT/usr/include/intel-pt.h"
		test -n "$(find "$ROOT/usr/share/man/man3" -name 'pt_library_version.3*' -print -quit)"
		cat > ipt-test.c <<'EOF'
#include <intel-pt.h>
#include <stdio.h>
#include <string.h>
int main(void)
{
	struct pt_version v = pt_library_version();
	printf("%u.%u\n", v.major, v.minor);
	uint8_t buf[64];
	memset(buf, 0, sizeof(buf));
	struct pt_config cfg;
	pt_config_init(&cfg);
	cfg.begin = buf;
	cfg.end = buf + sizeof(buf);
	struct pt_packet_decoder *d = pt_pkt_alloc_decoder(&cfg);
	if (!d)
		return 2;
	int r = pt_pkt_sync_forward(d);
	pt_pkt_free_decoder(d);
	return r == -pte_eos ? 0 : 3;
}
EOF
		gcc -I"$ROOT/usr/include" ipt-test.c -o ipt-test -L"$ROOT/usr/lib" -lipt
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./ipt-test)" = "$VER"
	]],
		{ VER = version }
	)
	return true
end
