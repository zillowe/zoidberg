local version = ZOI.VERSION or "1.26.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (Arch Linux builds the signed git tag). The hash is
-- Alpine Linux's (unbound 1.26.3 APKBUILD sha512sums).
local sha512 =
	"b6872d317483ced1a556bdf52c1189235ac309d2535dd10fae5c60d3af4664962d0919a767f297156bee610ac6294427516453bbbd4a0487fb4cafec7b0d4136"
-- The tarball is signed with the NLnet Labs releases signing key G2 (as
-- ldns's), published by upstream at
-- https://nlnetlabs.nl/downloads/keys/releases-g2.asc. Arch Linux's
-- validpgpkeys are the developers' keys that sign the git tags.
local signing_key = "231018690C4D903EF419146AA144323DEAACDF45"

-- As Arch Linux builds it, with DNSTAP logging (fstrm and protobuf-c) and
-- the Redis cache back end (cachedb, on hiredis). Arch Linux ships it as
-- one package; here `libs` is libunbound
-- alone (`zoi:@core/unbound:libs`, for gnutls's DANE library) so that its
-- users do not pull in the daemon and Python; `main` is the resolver, its
-- tools and the Python bindings (pyunbound).

metadata({
	name = "unbound",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Validating, recursive, and caching DNS resolver",
	website = "https://unbound.net/",
	git = "https://github.com/NLnetLabs/unbound",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "NLnet Labs",
		website = "https://nlnetlabs.nl/",
	},
	sub_packages = { "main", "libs" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"unbound",
			"unbound-anchor",
			"unbound-checkconf",
			"unbound-control",
			"unbound-control-setup",
			"unbound-host",
		},
		libs = {},
	},
	sub_provides = {
		main = {},
		libs = { "libunbound.so" },
	},
	backup = { "${usrroot}/etc/unbound/unbound.conf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			commands = { "unbound" },
			hints = { dnf = "unbound", pacman = "unbound" },
		},
		libs = {
			libs = { "libunbound.so.8" },
			hints = { dnf = "unbound-libs", pacman = "unbound" },
		},
	},
	tags = { "c", "daemon", "library", "dns", "dnssec", "networking" },
	sources = {
		{
			url = {
				"https://nlnetlabs.nl/downloads/unbound/unbound-" .. version .. ".tar.gz",
				"https://unbound.net/downloads/unbound-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/libevent",
					"zoi:@core/libnghttp2",
					"zoi:@core/libngtcp2",
					"zoi:@core/libsodium",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/swig",
					"zoi:@core/systemd",
					"zoi:@main/fstrm:dev",
					"zoi:@main/hiredis:dev",
					"zoi:@main/protobuf-c:compiler",
					"zoi:@main/protobuf-c:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/dnssec-anchors",
					"zoi:@core/expat",
					"zoi:@core/glibc",
					"zoi:@core/libevent",
					"zoi:@core/libnghttp2",
					"zoi:@core/libngtcp2",
					"zoi:@core/libsodium",
					"zoi:@core/openssl",
					"zoi:@core/python",
					"zoi:@core/systemd:libs",
					"zoi:@core/unbound:libs",
					"zoi:@main/fstrm",
					"zoi:@main/hiredis",
					"zoi:@main/protobuf-c",
				},
			},
			-- libunbound is built from the daemon's common objects, so it
			-- links the same crypto, transport, DNSTAP and cachedb libraries
			-- (as Fedora's unbound-libs); not systemd, Python or expat.
			libs = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libevent",
					"zoi:@core/libnghttp2",
					"zoi:@core/libngtcp2",
					"zoi:@core/libsodium",
					"zoi:@core/openssl",
					"zoi:@main/fstrm",
					"zoi:@main/hiredis",
					"zoi:@main/protobuf-c",
				},
			},
		},
	},
})

local src = "unbound-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-trust-anchor-file.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Arch Linux's options. Built once, for both sub-packages' runs.
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--sbindir=/usr/bin",
			"--disable-rpath",
			"--disable-static",
			"--enable-dnscrypt",
			"--enable-dnstap",
			"--enable-pie",
			"--enable-relro-now",
			"--enable-subnet",
			"--enable-systemd",
			"--enable-tfo-client",
			"--enable-tfo-server",
			"--enable-cachedb",
			"--with-libhiredis",
			"--with-conf-file=/etc/unbound/unbound.conf",
			"--with-pidfile=/run/unbound.pid",
			"--with-rootkey-file=/etc/trusted-key.key",
			"--with-libevent",
			"--with-libnghttp2",
			"--with-libngtcp2",
			"--with-pyunbound",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove({
			"usr/include",
			"usr/lib/libunbound.so*",
			"usr/lib/pkgconfig",
			"usr/share/man/man3",
		})
		sh.run(
			[[
			install -Dm644 "$SRC/contrib/unbound.service" -t "$ROOT/usr/lib/systemd/system"
			install -Dm644 "$PKGLUADIR/files/unbound.sysusers" "$ROOT/usr/lib/sysusers.d/unbound.conf"
			install -Dm644 "$PKGLUADIR/files/unbound.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/unbound.conf"
		]],
			{ SRC = src }
		)
		zcp("${pkgluadir}/hooks/unbound-trusted-key.hook.yaml", "${pkgstore}/hooks/unbound-trusted-key.hook.yaml")
	elseif sub == "libs" then
		files.keep({
			"usr/include/unbound.h",
			"usr/lib/libunbound.so*",
			"usr/lib/pkgconfig/libunbound.pc",
			"usr/share/man/man3/libunbound.3",
		})
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "libs" then
		-- A lookup of a name from a hosts file, through the staged library
		-- (no network needed).
		sh.run([[
			test -f "$ROOT/usr/lib/pkgconfig/libunbound.pc"
			w="$(mktemp -d "$PWD/unbound-test.XXXXXX")"
			cd "$w"
			printf '192.0.2.7 zoi.test\n' > hosts
			cat > t.c <<'C'
#include <stdio.h>
#include <arpa/inet.h>
#include <unbound.h>
int main(void)
{
	struct ub_ctx *ctx = ub_ctx_create();
	struct ub_result *res = NULL;
	char addr[INET_ADDRSTRLEN];

	if (!ctx || ub_ctx_hosts(ctx, "hosts"))
		return 1;
	if (ub_resolve(ctx, "zoi.test", 1, 1, &res) || !res->havedata)
		return 1;
	inet_ntop(AF_INET, res->data[0], addr, sizeof addr);
	puts(addr);
	ub_resolve_free(res);
	ub_ctx_delete(ctx);
	return 0;
}
C
			gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lunbound
			test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = 192.0.2.7
			cd - >/dev/null
			rm -rf "$w"
		]])
	else
		-- Upstream's unit tests, as Arch Linux runs them; then the staged
		-- programs, against the build tree's libunbound (the libs
		-- sub-package's).
		sh.run(
			[[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$PWD/$SRC/.libs"
			"$ROOT/usr/bin/unbound" -V | grep -qF "Version $VER"
			"$ROOT/usr/bin/unbound" -V | grep -q 'enable-dnstap'
			"$ROOT/usr/bin/unbound" -V | grep -q 'cachedb'
			grep -q '^\s*trust-anchor-file: "/etc/unbound/trusted-key.key"' "$ROOT/etc/unbound/unbound.conf"
			test -f "$ROOT/usr/lib/systemd/system/unbound.service"
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c 'import unbound; assert unbound.ub_version()'
		]],
			{ SRC = src, VER = version }
		)
	end
	return true
end
