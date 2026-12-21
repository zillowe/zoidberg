local version = ZOI.VERSION or "6.9.10"
local sha512 = "f7cf33008ca0181322fb8efc8e6bb67a1f81677095a33d88134781b804e6a9fbf675f05789d762fdd3d9f0171f8dc4c2e960c2b6a09ddd03bfd35a5ab0920317"
-- Upstream does not sign its releases; the tarball is pinned by hash. The
-- hash matches Gentoo's Manifest (sha512) and Arch Linux's PKGBUILD (sha256).

metadata({
	name = "oniguruma",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A regular expressions library",
	website = "https://github.com/kkos/oniguruma",
	git = "https://github.com/kkos/oniguruma",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "K.Kosako",
		website = "https://github.com/kkos/oniguruma",
	},
	bins = { "onig-config" },
	provides = { "libonig.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libonig.so.5" },
		hints = { dnf = "oniguruma", pacman = "oniguruma" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "regex" },
	sources = {
		{
			url = "https://github.com/kkos/oniguruma/releases/download/v" .. version .. "/onig-" .. version .. ".tar.gz",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "onig-$VER"
		./configure \
			--prefix=/usr \
			--enable-shared \
			--disable-static \
			--enable-binary-compatible-posix-api=yes
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "onig-$VER"
		make DESTDIR="$ROOT" install
		install -Dm644 doc/* -t "$ROOT/usr/share/doc/oniguruma"
		# Libtool archives are not shipped (as with Arch's !libtool).
		rm -f "$ROOT"/usr/lib/libonig.la
	]],
		opts
	)

	zlicense("onig-" .. version .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux's check() runs them (moved here from
	-- build()); then a program built against the staged library matches
	-- a pattern with a named group.
	cmd(
		[[
		make -C "onig-$VER" all-test
		test -e "$ROOT/usr/lib/libonig.so"
		"$ROOT/usr/bin/onig-config" --version | grep -qx "$VER"
		w="$(mktemp -d "$PWD/onig-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <string.h>
#include <oniguruma.h>
int main(void)
{
	OnigEncoding enc = ONIG_ENCODING_UTF8;
	OnigRegex reg;
	OnigErrorInfo einfo;
	OnigRegion *region = onig_region_new();
	const UChar *pat = (const UChar *)"(?<ver>\\d+\\.\\d+)";
	const UChar *str = (const UChar *)"zoi 1.36 ok";
	if (onig_initialize(&enc, 1) != ONIG_NORMAL)
		return 1;
	if (onig_new(&reg, pat, pat + strlen((const char *)pat), ONIG_OPTION_DEFAULT,
		     enc, ONIG_SYNTAX_DEFAULT, &einfo) != ONIG_NORMAL)
		return 2;
	const UChar *end = str + strlen((const char *)str);
	if (onig_search(reg, str, end, str, end, region, ONIG_OPTION_NONE) != 4)
		return 3;
	int n = onig_name_to_backref_number(reg, (const UChar *)"ver", (const UChar *)"ver" + 3, region);
	if (region->end[n] - region->beg[n] != 4)
		return 4;
	onig_region_free(region, 1);
	onig_free(reg);
	onig_end();
	return 0;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lonig
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
