local version = ZOI.VERSION or "1.20.3"
local sh = REQUIRE("sh")
-- Upstream publishes no signature; this is GitHub's archive of the tag,
-- pinned by Fedora's sources file (sha512). Arch Linux builds the git tag.
local sha512 =
	"3ce33c028dc92b902d08e30dd6ec71ca7eff9f729c7a62fd463d687286a10b068327ddc9a929b0102fcd0483a755370d2194af6f7ba65e66d17ac571b44b4ae9"

-- A client-side library for the iSCSI protocol, with the iscsi-ls,
-- iscsi-inq, iscsi-readcapacity16, iscsi-swp, iscsi-perf, iscsi-pr,
-- iscsi-discard, iscsi-md5sum and iscsi-rtpg tools. QEMU's iSCSI block
-- driver uses it. Built as Arch Linux builds it (autogen, no static
-- library, -Werror off; GnuTLS for CHAP's MD5, libgcrypt and popt), with
-- upstream's `make check` in test(). As Arch, no iSER (rdma-core is not
-- packaged) and no iscsi-test-cu (CUnit is not one of Arch's
-- dependencies).

metadata({
	name = "libiscsi",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Clientside library to implement the iSCSI protocol",
	website = "https://github.com/sahlberg/libiscsi",
	git = "https://github.com/sahlberg/libiscsi",
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ronnie Sahlberg and the libiscsi contributors",
		website = "https://github.com/sahlberg/libiscsi",
	},
	bins = {
		"iscsi-discard",
		"iscsi-inq",
		"iscsi-ls",
		"iscsi-md5sum",
		"iscsi-perf",
		"iscsi-pr",
		"iscsi-readcapacity16",
		"iscsi-rtpg",
		"iscsi-swp",
	},
	provides = { "libiscsi.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libiscsi.so.11" },
		hints = { dnf = "libiscsi", pacman = "libiscsi", apt = "libiscsi7" },
	},
	tags = { "c", "library", "iscsi", "storage", "network" },
	sources = {
		{
			url = "https://github.com/sahlberg/libiscsi/archive/" .. version .. ".tar.gz",
			name = "libiscsi-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/libgcrypt",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/popt",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gnutls",
			"zoi:@core/libgcrypt",
			"zoi:@core/popt",
		},
	},
})

local src = "libiscsi-" .. version

function build()
	sh.run(
		[[
		cd "$SRC"
		test -x configure || ./autogen.sh
		./configure --prefix=/usr --libdir=/usr/lib --disable-static --disable-werror
		make
	]],
		{ SRC = src }
	)
end

function package()
	sh.run([[make -C "$SRC" DESTDIR="$ROOT" install]], { SRC = src })
	zlicense(src .. "/COPYING")
	zlicense(src .. "/LICENCE-LGPL-2.1.txt")
	zlicense(src .. "/LICENCE-GPL-2.txt")
end

function test()
	-- Upstream's checks (Arch Linux's check()); then the staged tools,
	-- and a program built against the staged library parses an iSCSI URL.
	sh.run(
		[[
		make -C "$SRC" check
		test -e "$ROOT/usr/lib/libiscsi.so.11"
		test -x "$ROOT/usr/bin/iscsi-ls"
		w="$(mktemp -d "$PWD/libiscsi-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <stdint.h>
#include <string.h>
#include <iscsi/iscsi.h>
int main(void)
{
	struct iscsi_context *iscsi = iscsi_create_context("iqn.2026-12.io.zoi:test");
	if (!iscsi)
		return 1;
	struct iscsi_url *url = iscsi_parse_full_url(iscsi,
		"iscsi://127.0.0.1:3260/iqn.2026-12.io.zoi:target/3");
	if (!url || url->lun != 3 || strcmp(url->target, "iqn.2026-12.io.zoi:target") != 0)
		return 2;
	iscsi_destroy_url(url);
	iscsi_destroy_context(iscsi);
	return 0;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -liscsi
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
		rm -rf "$w"
	]],
		{ SRC = src }
	)
	return true
end
