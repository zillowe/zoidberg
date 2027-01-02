local version = ZOI.VERSION or "4.9.9"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the release tag (upstream publishes no tarball of its
-- own), as Arch Linux builds it; the hash matches its PKGBUILD and Fedora's
-- sources file (sha512).
local sha512 =
	"bd81ff8f4f382b92381f940d15f5fd81a300110f4a3e76ba8af30beaeb03ff7933308b2392794218d641065f05ca5012d2084db7192b57a3ed1d5de8c56fbedc"

-- The user-mode TCP/IP stack behind QEMU's user networking (-nic user) and
-- slirp4netns, as Arch Linux builds it, split into main and dev.

metadata({
	name = "libslirp",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "General purpose TCP-IP emulator",
	website = "https://gitlab.freedesktop.org/slirp/libslirp",
	git = "https://gitlab.freedesktop.org/slirp/libslirp",
	-- As Arch Linux: BSD-3-Clause and MIT (COPYRIGHT lists the files).
	license = "BSD-3-Clause AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Danny Gasparovski, the QEMU developers and the libslirp contributors",
		website = "https://gitlab.freedesktop.org/slirp/libslirp",
	},
	-- main: libslirp.so.0
	-- dev: its headers, libslirp.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libslirp.so" },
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
			libs = { "libslirp.so.0" },
			hints = { dnf = "libslirp", pacman = "libslirp", apt = "libslirp0" },
		},
	},
	tags = { "c", "library", "networking", "virtualization" },
	sources = {
		{
			url = {
				"https://gitlab.freedesktop.org/slirp/libslirp/-/archive/v"
					.. version
					.. "/libslirp-v"
					.. version
					.. ".tar.gz",
				"https://distfiles.alpinelinux.org/distfiles/edge/libslirp-v" .. version .. ".tar.gz",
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:dev",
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
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:dev",
					"zoi:@core/libslirp",
				},
			},
		},
	},
})

local src = "libslirp-v" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/libslirp.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libslirp.so.*" })
	end

	zlicense(src .. "/COPYRIGHT")
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		meson.test("build")
		sh.run([[test -e "$ROOT/usr/lib/libslirp.so.0"]])
	elseif sub == "dev" then
		-- A program built against the staged headers reports the library's
		-- version.
		sh.run(
			[[
			test -f "$ROOT/usr/include/slirp/libslirp.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" slirp
			cat > slirp-test.c <<'C'
#include <stdio.h>
#include <string.h>
#include <slirp/libslirp.h>
int main(int argc, char **argv)
{
	return strcmp(slirp_version_string(), argv[1]) == 0 ? 0 : 1;
}
C
			gcc slirp-test.c -o slirp-test -I"$ROOT/usr/include" $(pkg-config --cflags glib-2.0) \
				-Lbuild -lslirp $(pkg-config --libs glib-2.0)
			LD_LIBRARY_PATH="$PWD/build" ./slirp-test "$VER"
		]],
			{ VER = version }
		)
	end
	return true
end
