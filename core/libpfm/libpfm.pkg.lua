local version = ZOI.VERSION or "4.14.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Releases are not signed. The hash matches Fedora's sources file (sha512)
-- for the release tarball; Arch Linux builds the same tag from git.
local sha512 =
	"f12478fbf54f4e19020433788470b89cb0bd13cd358a1a32e6f67a81a2d8d55f29c0d74ab4a099de22d8557656674dd0556817b6aa5418c47008ee759459eb3b"

-- As Arch Linux: libpfm4, which encodes hardware performance events for
-- perf (`perf stat -e` with libpfm4 event names, in @core/linux-tools).
-- Arch's C23 patch (const results of strpbrk) is applied. The Python
-- bindings are not built (as Arch). Split as Fedora: main has the shared
-- library, dev the headers, .so link and API manual pages; no static
-- library.

metadata({
	name = "libpfm",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to encode performance events for use by perf tool",
	website = "https://perfmon2.sourceforge.net/",
	git = "https://git.code.sf.net/p/perfmon2/libpfm4",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stephane Eranian and the perfmon2 contributors",
		website = "https://perfmon2.sourceforge.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libpfm.so" },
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
			libs = { "libpfm.so.4" },
			hints = { dnf = "libpfm", pacman = "libpfm", apt = "libpfm4" },
		},
		dev = {
			hints = { dnf = "libpfm-devel", pacman = "libpfm", apt = "libpfm4-dev" },
		},
	},
	tags = { "c", "library", "performance", "kernel" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/perfmon2/libpfm4/libpfm-" .. version .. ".tar.gz",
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
					"zoi:@core/libpfm",
				},
			},
		},
	},
})

local src = "libpfm-" .. version

-- The same make options when building and installing; LDCONFIG=true, so
-- installing does not run ldconfig on the build host.
local make_opts = [[PREFIX=/usr LDCONFIG=true CONFIG_PFMLIB_NOPYTHON=y]]

function prepare()
	sh.run([[cd "$SRC" && patch -Np1 -i "$PKGLUADIR/patches/fix-c23-strpbrk.patch"]], { SRC = src })
end

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC" -j"$(nproc)" ]] .. make_opts, { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[make -C "$SRC" DESTDIR="$ROOT" install ]] .. make_opts, { SRC = src })
	files.remove({ "usr/lib/libpfm.a" })
	if sub == "main" then
		files.keep({ "usr/lib/libpfm.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libpfm.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The library initializes (it finds the host's PMU, or none) and
		-- reports its API version.
		main = [[
			test -e "$ROOT/usr/lib/libpfm.so.4"
			t="$(mktemp -d)"
			cat > "$t/p.c" <<'EOF'
#include <stdio.h>
#include <perfmon/pfmlib.h>
int main(void)
{
	if (pfm_initialize() != PFM_SUCCESS)
		return 1;
	printf("%d\n", PFM_MAJ_VERSION(pfm_get_version()));
	pfm_terminate();
	return 0;
}
EOF
			gcc -I"$SRC/include" "$t/p.c" -L"$ROOT/usr/lib" -l:libpfm.so.4 -o "$t/p"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$t/p" | grep -qx 4
			rm -r "$t"
		]],
		dev = [[
			test -f "$ROOT/usr/include/perfmon/pfmlib.h"
			test -L "$ROOT/usr/lib/libpfm.so"
			test -f "$ROOT/usr/share/man/man3/pfm_initialize.3"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
