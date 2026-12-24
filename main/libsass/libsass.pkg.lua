local version = ZOI.VERSION or "3.6.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds; the hash
-- matches Fedora's sources file (sha512), and its sha256 Arch Linux's
-- PKGBUILD. Upstream does not sign it.
local sha512 =
	"659828c854af391c10a16954425fbeeb5fa036189dea45555cd8046338f7469eb7f8d84134030ce644921514b8f397ef6070b56dfb116ea7ce94328d64576518"

-- The C/C++ Sass compiler library behind sassc, which GTK, libadwaita,
-- gnome-shell and the themes use to build their stylesheets. Built as Arch
-- Linux's libsass (autotools, the version passed in as Arch does: the
-- archive has no git metadata to read it from). Split into main (the
-- library) and dev (headers, .so link and pkg-config file).

metadata({
	name = "libsass",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C implementation of the Sass CSS preprocessor (library)",
	website = "https://sass-lang.com/libsass/",
	git = "https://github.com/sass/libsass",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hampton Catlin, Michael Mifsud, Marcel Greter and the LibSass contributors",
		website = "https://github.com/sass/libsass",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libsass.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libsass.so.1" },
			hints = { dnf = "libsass", pacman = "libsass", apt = "libsass1" },
		},
	},
	tags = { "c++", "library", "css", "sass" },
	sources = {
		{
			url = "https://github.com/sass/libsass/archive/" .. version .. "/libsass-" .. version .. ".tar.gz",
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
					"zoi:@core/libtool",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libsass",
				},
			},
		},
	},
})

local src = "libsass-" .. version
local dev_files = { "usr/include", "usr/lib/libsass.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && LIBSASS_VERSION="$VER" autoreconf -fi]], { SRC = src, VER = version })
	end)
end

function build()
	once.run("built", function()
		sh.run([[cd "$SRC" && LIBSASS_VERSION="$VER" ./configure --prefix=/usr --disable-static]], {
			SRC = src,
			VER = version,
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library compiles a stylesheet with a variable and a
		-- nested rule, and reports its version.
		main = [[
			test -e "$ROOT/usr/lib/libsass.so.1"
			# The headers and the .so link are in :dev: a whole copy to build with.
			all="$PWD/all"
			make -C "$SRC" DESTDIR="$all" install >/dev/null
			cat > sass-test.c <<'EOF'
#include <sass/context.h>
#include <stdio.h>
#include <string.h>
int main(void) {
	char *in = sass_copy_c_string("$c: #123456; a { b { color: $c; } }");
	struct Sass_Data_Context *d = sass_make_data_context(in);
	struct Sass_Context *c = sass_data_context_get_context(d);
	struct Sass_Options *o = sass_context_get_options(c);
	sass_option_set_output_style(o, SASS_STYLE_COMPRESSED);
	if (sass_compile_data_context(d) != 0) return 1;
	const char *out = sass_context_get_output_string(c);
	if (strstr(out, "a b{color:#123456}") == NULL) { fputs(out, stderr); return 2; }
	if (strcmp(libsass_version(), "]] .. version .. [[") != 0) return 3;
	sass_delete_data_context(d);
	return 0;
}
EOF
			cc -o sass-test sass-test.c -I"$all/usr/include" -L"$all/usr/lib" -lsass
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./sass-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/sass.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libsass)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
