local version = ZOI.VERSION or "1.0.11"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"5ab9135e20a7f476e0c74c0b616456e6da9b5e2f8cb44ad4680db90bdb653db50b09f73d4787d7baf418dc5341db0f1068c8122d4f80193b0d9bce327cd3b5ec"
-- Release signing key (Christian Grothoff), matching Arch Linux's
-- validpgpkeys. The sha256 of the same file matches Arch's.
local signing_key = "D8423BCB326C7907033929C7939E6BE1E29FC3CC"

-- As Arch Linux builds it, with upstream's test suite (which uses libcurl
-- as its client, hence --enable-curl).

metadata({
	name = "libmicrohttpd",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Small C library to run an HTTP server as part of another application",
	website = "https://www.gnu.org/software/libmicrohttpd/",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Grothoff, Evgeny Grin and others",
		website = "https://www.gnu.org/software/libmicrohttpd/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmicrohttpd.so.12" },
		hints = { dnf = "libmicrohttpd", pacman = "libmicrohttpd" },
	},
	tags = { "c", "library", "http", "server" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/libmicrohttpd/libmicrohttpd-" .. version .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/libmicrohttpd/libmicrohttpd-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/libmicrohttpd/libmicrohttpd-" .. version .. ".tar.gz",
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
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gnutls",
		},
	},
})

local src = "libmicrohttpd-" .. version

function prepare()
	-- 0001: the release header still reports 1.0.10 (Arch fixes it with
	-- sed).
	once.run("prepared", function()
		sh.run(
			[[cd "$SRC" && patch -Np1 -i "$PKGLUADIR/patches/0001-Set-MHD_VERSION-to-1.0.11.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Arch Linux's options; HTTPS through GnuTLS.
	autotools.configure(src, {
		"--disable-dependency-tracking",
		"--disable-static",
		"--disable-examples",
		"--enable-curl",
		"--enable-https=yes",
		"--enable-largefile",
		"--enable-messages",
		"--with-pic",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -f "$ROOT/usr/share/info/dir"
	]])
	zlicense(src .. "/COPYING")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README")
end

function test()
	-- Upstream's test suite (HTTP and HTTPS over loopback with libcurl),
	-- as Arch Linux runs it; then a server built against the staged
	-- library answers a request from curl.
	autotools.check(src)
	sh.run(
		[[
		w="$(mktemp -d "$PWD/mhd-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <microhttpd.h>
static enum MHD_Result answer(void *cls, struct MHD_Connection *c, const char *url,
	const char *method, const char *version, const char *data, size_t *size, void **ptr)
{
	static const char body[] = "hello from zoi";
	struct MHD_Response *r = MHD_create_response_from_buffer_static(strlen(body), body);
	enum MHD_Result ret = MHD_queue_response(c, MHD_HTTP_OK, r);
	MHD_destroy_response(r);
	return ret;
}
int main(void)
{
	if (strcmp(MHD_get_version(), VER))
		return 1;
	struct MHD_Daemon *d = MHD_start_daemon(MHD_USE_INTERNAL_POLLING_THREAD, 0,
		NULL, NULL, &answer, NULL, MHD_OPTION_END);
	if (!d)
		return 2;
	const union MHD_DaemonInfo *i = MHD_get_daemon_info(d, MHD_DAEMON_INFO_BIND_PORT);
	char cmd[128];
	snprintf(cmd, sizeof(cmd), "curl -fsS http://127.0.0.1:%u/", i->port);
	FILE *p = popen(cmd, "r");
	char got[64] = { 0 };
	fread(got, 1, sizeof(got) - 1, p);
	int rc = pclose(p);
	MHD_stop_daemon(d);
	return rc == 0 && strcmp(got, "hello from zoi") == 0 ? 0 : 3;
}
C
		gcc -DVER="\"$VER\"" -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lmicrohttpd
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
