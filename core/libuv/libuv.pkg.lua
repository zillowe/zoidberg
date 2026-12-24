local version = ZOI.VERSION or "1.53.0"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"751837a07bc92e7938c3ebd94535461e65eec918e6ef9591481063107fc3b103dc0ea63e1192178b5107765492a0feb8012afcd984d98b2514afb7cdb0e4014e"
-- Release signing key (Santiago Gimeno), one of the maintainer keys Arch
-- Linux lists. Arch builds the signed git tag; this is upstream's signed
-- release tarball from dist.libuv.org, whose hash matches Gentoo's
-- Manifest (sha512).
local signing_key = "612F0EAD9401622379DF4402F28C3C8DA33C03BE"

-- As Arch Linux builds it, with upstream's test suite as Arch runs it.

metadata({
	name = "libuv",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Multi-platform support library with a focus on asynchronous I/O",
	website = "https://libuv.org/",
	git = "https://github.com/libuv/libuv",
	-- The documentation (here the man page) is CC-BY-4.0.
	license = "MIT AND BSD-2-Clause AND ISC AND CC-BY-4.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "libuv project contributors",
		website = "https://github.com/libuv/libuv",
	},
	provides = { "libuv.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libuv.so.1" },
		hints = { dnf = "libuv", pacman = "libuv" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "async-io", "event-loop" },
	sources = {
		{
			url = "https://dist.libuv.org/dist/v" .. version .. "/libuv-v" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".sign",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- autoconf, automake and libtool for autogen.sh
					"zoi:@core/gcc",
					"zoi:@core/make",
					-- Builds the man page.
					"zoi:@core/python/sphinx",
					"zoi:@core/python/sphinx-copybutton",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libnsl",
		},
	},
})

local src = "libuv-v" .. version

-- Tests Arch Linux removes from the suite: they fail on build servers
-- (multicast and IPv6 link-local addresses), not in libuv.
local skipped_tests = { "udp_multicast_join", "tcp_connect6_link_local" }

function prepare()
	once.run("prepared", function()
		local seds = {}
		for _, t in ipairs(skipped_tests) do
			table.insert(seds, "-e '/" .. t .. "/d'")
		end
		sh.run([[sed ]] .. table.concat(seds, " ") .. [[ -i "$SRC/test/test-list.h"]], { SRC = src })
		sh.run([[cd "$SRC" && ./autogen.sh]], { SRC = src })
	end)
end

function build()
	-- Arch Linux's options, and the manual page (Sphinx).
	autotools.configure(src)
	autotools.make(src)
	sh.run([[make -C "$SRC/docs" man]], { SRC = src })
end

function package()
	autotools.install(src)
	sh.run(
		[[
		cd "$SRC"
		find "$ROOT/usr/lib" -name '*.la' -delete
		install -Dm644 AUTHORS "$ROOT/usr/share/doc/libuv/AUTHORS"
		install -Dm644 README.md "$ROOT/usr/share/doc/libuv/README.md"
		install -Dm644 ChangeLog "$ROOT/usr/share/doc/libuv/ChangeLog"
		install -Dm644 docs/build/man/libuv.1 "$ROOT/usr/share/man/man1/libuv.1"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE-extra")
	zlicense(src .. "/LICENSE-docs")
end

function test()
	-- Upstream's test suite (event loop, timers, TCP/UDP over loopback,
	-- pipes, processes, file system), as Arch Linux runs it, without the
	-- skipped tests above; then the staged library's version.
	-- CI builds as root, which the suite refuses unless told.
	sh.run([[export UV_RUN_AS_ROOT=1; make -C "$SRC" check]], { SRC = src })
	sh.run(
		[[
		test -f "$ROOT/usr/lib/pkgconfig/libuv.pc"
		w="$(mktemp -d "$PWD/libuv-test.XXXXXX")"
		cd "$w"
		printf '#include <stdio.h>\n#include <uv.h>\nint main(void) { puts(uv_version_string()); return 0; }\n' > t.c
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -luv
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = "$VER"
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
