local version = ZOI.VERSION or "7.10.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512; Arch Linux is still on 7.8.2,
-- pinned by sha256). Upstream publishes no signature.
local sha512 =
	"22f6b5253b4756cce1687015849558c3391593b8298bddc8ef1a2c037847f633fe1291c013034b1f720dafd599787d545fba473325561179e9eb1bbcd24eee61"

-- Semi-portable access to the processor's atomic memory operations (the
-- Boehm GC's companion library; LibreOffice uses it, --with-system-
-- libatomic-ops), built as Arch Linux builds it: configure with shared
-- and no static libraries, upstream's tests. The documentation stays out,
-- as Arch (options=(!docs)).
--
-- main: libatomic_ops and libatomic_ops_gpl
-- dev:  the headers, .so links and pkg-config file

metadata({
	name = "libatomic_ops",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Semi-portable access to hardware-provided atomic memory operations",
	website = "https://github.com/bdwgc/libatomic_ops",
	git = "https://github.com/bdwgc/libatomic_ops",
	license = "MIT AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hans Boehm and Ivan Maidanski",
		website = "https://github.com/bdwgc/libatomic_ops",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libatomic_ops.so", "libatomic_ops_gpl.so" },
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
			libs = { "libatomic_ops.so.1" },
			hints = { dnf = "libatomic_ops", pacman = "libatomic_ops", apt = "libatomic-ops-dev" },
		},
	},
	tags = { "c", "library", "atomics", "concurrency" },
	sources = {
		{
			url = "https://github.com/bdwgc/libatomic_ops/releases/download/v"
				.. version
				.. "/libatomic_ops-"
				.. version
				.. ".tar.gz",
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
				},
			},
			dev = {
				required = {
					"zoi:@main/libatomic_ops",
				},
			},
		},
	},
})

local src = "libatomic_ops-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libatomic_ops.so",
	"usr/lib/libatomic_ops_gpl.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--enable-shared", "--disable-docs" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	-- As Arch Linux (options=(!docs)): no documentation.
	sh.run([[rm -f "$ROOT"/usr/lib/*.la; rm -rf "$ROOT/usr/share/doc"]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make check, as Arch Linux's check()), then a
		-- compare-and-swap with the staged library.
		main = [[
			make -C "$SRC" check
			cat > ao-test.c <<'C'
#include <atomic_ops.h>
int main(void)
{
	volatile AO_t x = 1;
	if (!AO_compare_and_swap_full(&x, 1, 2))
		return 1;
	return AO_load(&x) == 2 ? 0 : 1;
}
C
			gcc -I"$SRC/src" ao-test.c -o ao-test -L"$ROOT/usr/lib" -l:libatomic_ops.so.1
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./ao-test
			rm -f ao-test ao-test.c
		]],
		dev = [[
			test -f "$ROOT/usr/include/atomic_ops.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion atomic_ops)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
