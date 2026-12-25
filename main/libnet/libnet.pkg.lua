local version = ZOI.VERSION or "1.3"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball; upstream signs nothing. The hash matches
-- Gentoo's Manifest (sha512).
local sha512 =
	"c434327108b61e73b61acc5f2b346d049ab5d58e494db21971368eac733a9a0a3e9d95e0b4523c20629b02ed0feef086c50c582719635f21e980c440d55dd462"

-- libnet, the packet construction and injection library, as Arch Linux
-- builds it (Arch builds the git tag and so runs autoreconf; the release
-- tarball ships its configure). CRIU links it to send TCP resets and
-- repair connections. The manual pages are made by Doxygen; the HTML
-- reference and its Graphviz call graphs are left out (Graphviz is only
-- for documentation, as the Zoidberg docs rules ask).

metadata({
	name = "libnet",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A library which provides API for commonly used low-level net functions",
	website = "https://github.com/libnet/libnet",
	git = "https://github.com/libnet/libnet",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mike D. Schiffman and the libnet contributors",
		website = "https://github.com/libnet/libnet",
	},
	bins = { "libnet-config" },
	provides = { "libnet.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnet.so.9" },
		hints = { dnf = "libnet", pacman = "libnet", apt = "libnet1" },
	},
	tags = { "c", "library", "networking" },
	sources = {
		{
			url = "https://github.com/libnet/libnet/releases/download/v" .. version .. "/libnet-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/make",
					-- pod2man
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
		},
	},
})

local src = "libnet-" .. version

function build()
	autotools.configure(src, {
		"--disable-static",
		"--enable-doxygen-doc",
		"--enable-doxygen-man",
		"--disable-doxygen-html",
		"--disable-doxygen-dot",
	})
	autotools.as_needed(src)
	-- pod2man is in Perl's script directory, which only login shells have
	-- on PATH (/etc/profile.d/perlbin.sh). Every later make would run
	-- fixmanpages again and append its sections to the pages again.
	sh.run(
		[[
		export PATH="$PATH:/usr/bin/core_perl"
		make -C "$SRC" -j"$(nproc)"
		test -s "$SRC/doc/man/man3/libnet.3"
		printf '#!/bin/sh\n' > "$SRC/doc/fixmanpages"
	]],
		{ SRC = src }
	)
end

function package()
	autotools.install(src)
	-- Libtool archives are not shipped (as with Arch's !libtool).
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		ls "$ROOT"/usr/share/man/man3/libnet*.3 >/dev/null
	]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's unit tests are left out: the release tarball lacks the
	-- scripts that run them (test/setup.sh, tap-driver.sh), and they open
	-- raw sockets. A program built against the staged library reads its
	-- version banner.
	sh.run(
		[[
		test "$("$ROOT/usr/bin/libnet-config" --libs)" = "-L/usr/lib -lnet"
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libnet)" = "$VER"
		cat > t.c <<'EOF'
#include <libnet.h>
#include <string.h>
int main(void) {
	return strncmp(libnet_version(), "libnet version", 14) != 0;
}
EOF
		cc -I"$ROOT/usr/include" t.c -L"$ROOT/usr/lib" -lnet -o t
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		rm -f t t.c
	]],
		{ VER = version }
	)
	return true
end
