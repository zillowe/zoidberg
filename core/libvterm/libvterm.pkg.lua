local version = ZOI.VERSION or "0.3.3"
local sh = REQUIRE("sh")
local sha512 =
	"0117f71988d2c3c1b5e46d0778ce491a8ab9033f3afc9a9905b6d52d0e2adb59ee101667826281470e4c9de5178cbe966f4ecb2c7673e9644c7ca3508491bb49"
-- Upstream publishes no signatures. The release tarball is pinned by hash,
-- which matches Arch Linux's PKGBUILD (sha256) and Gentoo's Manifest
-- (sha512). Releases are grouped by major and minor version (v0.3).
local series = string.match(version, "^(%d+%.%d+)") or "0.3"

-- As Arch Linux builds it. Arch runs no tests; test() runs upstream's
-- `make test` (terminal escape sequence scripts, run with Perl).

metadata({
	name = "libvterm",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Abstract library implementation of a VT220/xterm/ECMA-48 terminal emulator",
	website = "https://www.leonerd.org.uk/code/libvterm/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Paul Evans",
		website = "https://www.leonerd.org.uk/",
	},
	bins = { "unterm", "vterm-ctrl", "vterm-dump" },
	provides = { "libvterm.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libvterm.so.0" },
		hints = { dnf = "libvterm", pacman = "libvterm" },
	},
	tags = { "c", "library", "terminal" },
	sources = {
		{
			url = "https://launchpad.net/libvterm/trunk/v" .. series .. "/+download/libvterm-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- libtool links the library.
					"zoi:@core/gcc",
					"zoi:@core/make",
					-- Generates the character tables.
					"zoi:@core/perl",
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

local src = "libvterm-" .. version

function build()
	-- Arch Linux's options (upstream's Makefile, with libtool).
	sh.run([[make -C "$SRC" PREFIX=/usr]], { SRC = src })
end

function package()
	sh.run([[
		make -C "$SRC" PREFIX=/usr DESTDIR="$ROOT" install
		rm -f "$ROOT"/usr/lib/*.la "$ROOT"/usr/lib/*.a
	]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (escape sequences fed to the terminal model, its
	-- screen and state checked); then the staged library and header.
	sh.run([[make -C "$SRC" PREFIX=/usr test]], { SRC = src })
	sh.run([[
		test -e "$ROOT/usr/lib/libvterm.so.0"
		test -f "$ROOT/usr/include/vterm.h"
		test -f "$ROOT/usr/lib/pkgconfig/vterm.pc"
	]])
	return true
end
