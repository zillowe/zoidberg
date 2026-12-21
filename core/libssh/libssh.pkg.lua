local version = ZOI.VERSION or "0.12.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash is Alpine Linux's (libssh 0.12.2 APKBUILD sha512sums); Arch
-- Linux's sha256 is for the same tarball.
local sha512 =
	"92b95d64772906fc0fe497fed4dc34a160f2397f71ef3871dc1ea0fe1e8e3c00df699ed0efdc0b754feb23e2140bda17be41d16aee48ff715487384023fdd467"
-- Release signing keys, as Arch Linux's validpgpkeys: the libssh release
-- key (which signs the 0.12 releases) and Andreas Schneider's.
local signing_keys = {
	"88A228D89B07C2C77D0C780903D5DF8CFDD3E8E7",
	"8DFF53E18F2ABC8D8F3C92237EE0FC4DCC014E3D",
}

-- As Arch Linux builds it: OpenSSL, zlib, no GSSAPI, and upstream's unit
-- tests, with the Doxygen HTML reference in the docs sub-package (Arch's
-- libssh-docs).

metadata({
	name = "libssh",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library for accessing ssh client services through C libraries",
	website = "https://www.libssh.org/",
	git = "https://git.libssh.org/projects/libssh.git",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aris Adamantiadis, Andreas Schneider and the libssh contributors",
		website = "https://www.libssh.org/",
	},
	provides = { "libssh.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			libs = { "libssh.so.4" },
			hints = { dnf = "libssh", pacman = "libssh" },
			-- Where the host lacks it, Zoi (1.31+) installs only its
			-- libraries, privately (lib/zoi-private), for the programs that
			-- need them.
			private = true,
		},
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	-- Libraries of sub-packages other than the ones above.
	sub_provides = { docs = {} },
	tags = { "c", "library", "ssh", "networking" },
	sources = {
		{
			url = "https://www.libssh.org/files/" .. version:match("^(%d+%.%d+)") .. "/libssh-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/cmocka",
					-- the HTML reference
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					-- ssh-keygen, for the key tests (as Arch Linux).
					"zoi:@core/openssh",
					"zoi:@core/openssl",
					"zoi:@core/python",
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
					"zoi:@core/openssl",
					"zoi:@core/zlib",
				},
			},
			docs = {},
		},
	},
})

local src = "libssh-" .. version

function build()
	-- Arch Linux's options, and its docs target.
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DWITH_GSSAPI=OFF",
			"-DWITH_ZLIB=ON",
			"-DUNIT_TESTING=ON",
		})
		cmake.build("build")
		sh.run([[cmake --build build --target docs]])
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[
			install -d "$ROOT/usr/share/doc/libssh"
			cp -r build/doc/html "$ROOT/usr/share/doc/libssh/"
		]])
		files.keep({ "usr/share/doc/libssh" })
	else
		cmake.install("build")
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[test -f "$ROOT/usr/share/doc/libssh/html/index.html"]])
		return true
	end
	-- Upstream's unit tests, as Arch Linux runs them; then the staged
	-- library's version.
	cmake.test("build")
	sh.run(
		[[
		test -f "$ROOT/usr/lib/pkgconfig/libssh.pc"
		test -f "$ROOT/usr/lib/cmake/libssh/libssh-config.cmake"
		w="$(mktemp -d "$PWD/libssh-test.XXXXXX")"
		cd "$w"
		printf '#include <stdio.h>\n#include <libssh/libssh.h>\nint main(void) { if (ssh_init()) return 1; puts(ssh_version(0)); ssh_finalize(); return 0; }\n' > t.c
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lssh
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t | grep -q "^$VER/"
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
