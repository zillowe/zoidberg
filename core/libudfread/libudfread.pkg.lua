local version = ZOI.VERSION or "1.2.0"
local meson = REQUIRE("meson")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- VideoLAN's release tarball, pinned by the sha512 VideoLAN publishes next
-- to it (libudfread-1.2.0.tar.xz.sha512; Homebrew's sha256 matches).
-- Upstream does not sign it.
local sha512 =
	"e3ed8dc7fab472ad382b1b6cd068f1dc0084c34e5ec2c460c1dd84fa14a9d368c4d7af08a23efc5057e7f021f5812222c01247d5f304632716c94fc8c689a1a2"

-- A shared library, as Alpine Linux and Fedora build it. Arch Linux builds
-- it into libbluray from libbluray's git submodule instead; here
-- core/libbluray links this one. Upstream has no tests and the examples
-- are off (their default).

metadata({
	name = "libudfread",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for reading UDF file systems from raw devices and images",
	website = "https://code.videolan.org/videolan/libudfread",
	git = "https://code.videolan.org/videolan/libudfread.git",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "VideoLAN and the libudfread authors",
		website = "https://code.videolan.org/videolan/libudfread",
	},
	-- main: libudfread.so.3
	-- dev: the headers, libudfread.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libudfread.so" },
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
			libs = { "libudfread.so.3" },
			hints = { dnf = "libudfread", apt = "libudfread3" },
		},
	},
	tags = { "c", "library", "filesystem", "udf", "video" },
	sources = {
		{
			url = "https://download.videolan.org/pub/videolan/libudfread/libudfread-" .. version .. ".tar.xz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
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
					"zoi:@core/libudfread",
				},
			},
		},
	},
})

local src = "libudfread-" .. version
local build_dir = "build"

function build()
	once.run("built", function()
		meson.setup(src, build_dir, { "-Ddefault_library=shared" })
		meson.compile(build_dir)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	meson.install(build_dir)
	if sub == "main" then
		files.keep({ "usr/lib/libudfread.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libudfread.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			readelf -d "$ROOT/usr/lib/libudfread.so.3" | grep -q 'SONAME.*libudfread.so.3'
			readelf -Ws --dyn-syms "$ROOT/usr/lib/libudfread.so.3" | grep -q ' udfread_open$'
		]],
		-- A program built against the staged library reports its version
		-- and fails cleanly on a file that is not a UDF image. The library
		-- itself is in main: the one just built.
		dev = [[
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libudfread)" = "$VER"
			w="$(mktemp -d "$PWD/libudfread-test.XXXXXX")"
			cat > "$w/t.c" <<'C'
#include <stdio.h>
#include <udfread/udfread.h>
#include <udfread/udfread-version.h>
int main(int argc, char **argv)
{
	int major, minor, micro;
	udfread *u = udfread_init();
	if (!u)
		return 1;
	if (udfread_open(u, argv[1]) == 0)
		return 2;
	udfread_close(u);
	udfread_get_version(&major, &minor, &micro);
	if (major != UDFREAD_VERSION_MAJOR || minor != UDFREAD_VERSION_MINOR)
		return 3;
	printf("%d.%d.%d\n", major, minor, micro);
	return 0;
}
C
			head -c 65536 /dev/zero > "$w/blank.img"
			gcc $(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --define-prefix --cflags libudfread) \
				"$w/t.c" -o "$w/t" -Lbuild/src -ludfread
			test "$(LD_LIBRARY_PATH="$PWD/build/src" "$w/t" "$w/blank.img")" = "$VER"
			rm -rf "$w"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
