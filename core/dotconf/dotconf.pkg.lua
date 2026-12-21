local version = ZOI.VERSION or "1.4.1"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag (upstream publishes no tarball of
-- its own, nor a signature), as Arch Linux builds it. No distribution
-- publishes a sha512 for it, so it is pinned by Arch Linux's sha256 (dotconf
-- 1.4.1 PKGBUILD sha256sums, same URL).
local sha256 = "5922c46cacf99b2ecc4853d28a2bda4a489292e73276e604bd9cba29dfca892d"

-- As Arch Linux builds it. The archive of the tag has no configure, so it
-- is generated first (as Arch Linux does).

metadata({
	name = "dotconf",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A C library for parsing configuration files",
	website = "https://github.com/williamh/dotconf",
	git = "https://github.com/williamh/dotconf",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lukas Schröder and William Hubbs",
		website = "https://github.com/williamh/dotconf",
	},
	provides = { "libdotconf.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libdotconf.so.0" },
		hints = { dnf = "dotconf", pacman = "dotconf" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "configuration" },
	sources = {
		{
			url = "https://github.com/williamh/dotconf/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "dotconf-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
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

local src = "dotconf-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
	end)
end

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		# Upstream's examples and its copy of the licence.
		rm -rf "$ROOT/usr/share/doc"
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream has no test suite: a configuration file parsed with the
	-- staged library.
	sh.run([[
		test -f "$ROOT/usr/lib/pkgconfig/dotconf.pc"
		w="$(mktemp -d "$PWD/dotconf-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <string.h>
#include <dotconf.h>

static char value[64];

static DOTCONF_CB(cb_name)
{
	(void)ctx;
	(void)cmd;
	snprintf(value, sizeof value, "%s", cmd->data.str);
	return NULL;
}

static const configoption_t options[] = {
	{ "Name", ARG_STR, cb_name, NULL, CTX_ALL },
	LAST_OPTION
};

int main(void)
{
	configfile_t *c = dotconf_create("t.conf", options, NULL, CASE_INSENSITIVE);

	if (!c || !dotconf_command_loop(c))
		return 1;
	dotconf_cleanup(c);
	puts(value);
	return strcmp(value, "zoi") != 0;
}
C
		printf '# comment\nname zoi\n' > t.conf
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -ldotconf
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
