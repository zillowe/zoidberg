local version = ZOI.VERSION or "5.4"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"a5813796779f7a09c4845b4d995296692d88ab8fe889c7c97b1f868dec4b6f9c426bcb18dd051a6f49e2275d553374103460c1b700e78c4db7dc7eafd4c55342"
-- Release signing key (Mark J. Wielaard), listed in Arch Linux's validpgpkeys.
local signing_key = "28FF4B30A88D5523A7E2CBA20376A15C6FFC11CD"

-- As Rocky Linux builds it: with dwz (@core/dwz, find-debuginfo's
-- --run-dwz; Arch Linux patches configure to do without it) and gdb
-- (gdb-add-index, for find-debuginfo's --gdb-index) as dependencies, and
-- upstream's whole test suite. Rocky's one patch (skipping --check-elf
-- tests where eu-elflint fails) is in 5.4.

metadata({
	name = "debugedit",
	repo = "core",
	version = version,
	revision = "7",
	debug = { sub_package = true },
	description = "Tool to mangle source locations in .debug files",
	website = "https://sourceware.org/debugedit/",
	license = "GPL-3.0-or-later AND GPL-2.0-or-later AND LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The debugedit developers",
		website = "https://sourceware.org/debugedit/",
	},
	bins = { "debugedit", "find-debuginfo", "sepdebugcrcfix" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "debugedit" },
		hints = { dnf = "debugedit", pacman = "debugedit" },
	},
	tags = { "c", "cli", "elf", "debug" },
	sources = {
		{
			url = {
				"https://mirrors.kernel.org/sourceware/debugedit/" .. version .. "/debugedit-" .. version .. ".tar.xz",
				"https://sourceware.org/ftp/debugedit/" .. version .. "/debugedit-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- configure requires dwz (find-debuginfo --run-dwz)
					"zoi:@core/dwz",
					"zoi:@core/elfutils",
					"zoi:@core/gcc",
					-- configure requires gdb-add-index
					"zoi:@core/gdb",
					"zoi:@core/help2man",
					"zoi:@core/make",
					"zoi:@core/tar",
					"zoi:@core/xxhash",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/cpio",
			-- find-debuginfo --run-dwz
			"zoi:@core/dwz",
			"zoi:@core/elfutils",
			"zoi:@core/elfutils:libelf",
			-- gdb-add-index, which find-debuginfo --gdb-index runs
			"zoi:@core/gdb",
			"zoi:@core/glibc",
			"zoi:@core/xxhash",
		},
	},
})

local src = "debugedit-" .. version

function build()
	autotools.configure(src, {})
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING3")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

function test()
	-- Upstream's test suite, as Rocky Linux runs it, with find-debuginfo's
	-- --gdb-index (gdb-add-index) and --run-dwz (dwz) tests. Left out are
	-- the --check-elf tests: eu-elflint reports errors in what the current
	-- binutils write. Four of the five skip themselves for that; the ar one
	-- checks only its input and fails.
	-- Then the staged debugedit lists the source files of a program built
	-- with debugging information.
	autotools.check(src, { "TESTSUITEFLAGS=-k !check-elf" })
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/debugedit" --version | grep -F "$VER"
		grep -q 'gdb-add-index' "$ROOT/usr/bin/find-debuginfo"
		grep -q 'dwz' "$ROOT/usr/bin/find-debuginfo"
		w="$(mktemp -d "$PWD/debugedit-test.XXXXXX")"
		cd "$w"
		printf 'int main(void) { return 0; }\n' > zoi-prog.c
		gcc -g -O0 zoi-prog.c -o zoi-prog
		"$ROOT/usr/bin/debugedit" -l sources.list zoi-prog
		tr '\0' '\n' < sources.list | grep -q 'zoi-prog\.c$'
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
