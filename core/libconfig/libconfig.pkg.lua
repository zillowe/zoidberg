local version = ZOI.VERSION or "1.8.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds it; the hash
-- matches Arch's PKGBUILD and Alpine Linux's APKBUILD (sha512). Upstream
-- publishes no signature.
local sha512 =
	"c9e6e77e5f89e7ddc866c6fd22f5a4d968b55e07b55875757c48ad381d0236240f49a99f2b639d585cb72f2f938dfcfe7bbca46ac7f02f8dedf5593cea791c7f"

-- The C and C++ configuration file library FFADO reads its device
-- configuration with, as Arch Linux builds it (with the Texinfo manual),
-- split into main and dev.

metadata({
	name = "libconfig",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C/C++ configuration file library",
	website = "https://hyperrealm.github.io/libconfig/",
	git = "https://github.com/hyperrealm/libconfig",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mark Lindner and the libconfig contributors",
		website = "https://hyperrealm.github.io/libconfig/",
	},
	-- main: libconfig.so.15, libconfig++.so.15 and the manual (info)
	-- dev: their headers, .so links, pkg-config files and CMake files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libconfig.so", "libconfig++.so" },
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
			libs = { "libconfig.so.15", "libconfig++.so.15" },
			hints = { dnf = "libconfig", pacman = "libconfig", apt = "libconfig11" },
		},
	},
	tags = { "c", "c++", "library", "configuration" },
	sources = {
		{
			url = "https://github.com/hyperrealm/libconfig/archive/v" .. version .. "/libconfig-v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/bison",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/texinfo",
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
					"zoi:@core/libconfig",
				},
			},
		},
	},
})

local src = "libconfig-" .. version

function prepare()
	-- As Arch Linux: the tag's archive has no generated build files.
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fi]], { SRC = src })
	end)
end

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
	files.remove({ "usr/lib/libconfig.la", "usr/lib/libconfig++.la", "usr/share/info/dir" })
	if sub == "main" then
		files.keep({ "usr/lib/libconfig.so.*", "usr/lib/libconfig++.so.*", "usr/share/info" })
		sh.run(
			[[install -Dm644 "$SRC"/AUTHORS "$SRC"/ChangeLog "$SRC"/NEWS "$SRC"/README -t "$ROOT/usr/share/doc/libconfig"]],
			{ SRC = src }
		)
	elseif sub == "dev" then
		files.remove({ "usr/lib/libconfig.so.*", "usr/lib/libconfig++.so.*", "usr/share/info" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		autotools.check(src)
		sh.run([[
			test -e "$ROOT/usr/lib/libconfig.so.15"
			test -e "$ROOT/usr/lib/libconfig++.so.15"
		]])
	elseif sub == "dev" then
		-- A program built against the staged headers reads a setting.
		sh.run(
			[[
			test -f "$ROOT/usr/include/libconfig.h++"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libconfig libconfig++
			cat > libconfig-test.c <<'C'
#include <libconfig.h>
int main(void)
{
	config_t cfg;
	int v = 0;
	config_init(&cfg);
	if (config_read_string(&cfg, "zoi = { answer = 42; };") != CONFIG_TRUE)
		return 1;
	config_lookup_int(&cfg, "zoi.answer", &v);
	config_destroy(&cfg);
	return v == 42 ? 0 : 2;
}
C
			gcc -I"$ROOT/usr/include" libconfig-test.c -o libconfig-test -L"$SRC/lib/.libs" -lconfig
			LD_LIBRARY_PATH="$SRC/lib/.libs" ./libconfig-test
		]],
			{ SRC = src }
		)
	end
	return true
end
