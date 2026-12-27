local version = ZOI.VERSION or "4.0.8"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (a GitHub release asset); the hash matches
-- Gentoo's Manifest (sha512). Arch Linux builds the 4.0.9 git tag, for which
-- no distribution publishes a tarball hash yet. Upstream publishes no
-- signature.
local sha512 =
	"ae28ffb118b08aea0f732ecdcc0d3dd8ba1a7391214ba56163d2495ed49ce0890d3238639e25cf0fb563af496402f4322c1126be0587e5030c834b36f2285565"

-- The iCalendar (RFC 5545) library, as Arch Linux builds it (with ICU, the
-- C++ bindings and libical-glib, the system's time zone data, no Berkeley
-- DB, the GIR data and typelib of libical-glib), split into main, dev and
-- docs. BlueZ's OBEX daemon uses it. The API references: libical-glib's
-- with gi-docgen (Arch's libical-docs; it needs the GIR data, which is why
-- introspection is on) and the C API's with Doxygen and Graphviz (not part
-- of upstream's default build, so not in Arch Linux's). Not built: the Java
-- bindings (no JDK).

metadata({
	name = "libical",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Reference implementation of the iCalendar data type and serialization format",
	website = "https://libical.github.io/libical/",
	git = "https://github.com/libical/libical",
	license = "LGPL-2.1-only OR MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Allen Winter and the libical contributors",
		website = "https://libical.github.io/libical/",
	},
	-- main: libical, libicalss, libicalvcal, libicalvcard, their C++ bindings and
	--       libical-glib with its typelib
	-- dev: their headers, .so links, pkg-config and CMake files, GIR data,
	--      Vala bindings
	-- docs: the HTML API references (libical-glib and the C API)
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = {
			"libical-glib.so",
			"libical.so",
			"libical_cxx.so",
			"libicalss.so",
			"libicalss_cxx.so",
			"libicalvcal.so",
			"libicalvcard.so",
		},
		dev = {},
		docs = {},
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
			libs = { "libical.so.4.0" },
			hints = { dnf = "libical", pacman = "libical" },
		},
	},
	tags = { "c", "c++", "library", "calendar", "icalendar" },
	sources = {
		{
			url = "https://github.com/libical/libical/releases/download/v"
				.. version
				.. "/libical-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					-- the API references
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/icu",
					"zoi:@core/libxml2",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/tzdata",
					-- libical-glib's Vala bindings (vapigen).
					"zoi:@core/vala",
					"zoi:@main/graphviz",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/icu",
					"zoi:@core/libxml2",
					"zoi:@core/tzdata",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/libical",
				},
			},
			docs = {},
		},
	},
})

local src = "libical-" .. version

function build()
	once.run("built", function()
		-- Arch Linux's options, without the Java bindings (see above); then
		-- the Doxygen reference (its own target).
		cmake.configure(src, "build", {
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DLIBICAL_BUILD_TESTING=true",
			"-DLIBICAL_BUILD_EXAMPLES=false",
			"-DLIBICAL_BUILD_DOCS=true",
			"-DLIBICAL_GLIB_BUILD_DOCS=true",
			"-DLIBICAL_JAVA_BINDINGS=false",
			"-DLIBICAL_GOBJECT_INTROSPECTION=true",
			"-DLIBICAL_GLIB_VAPI=true",
			"-DCMAKE_DISABLE_FIND_PACKAGE_BerkeleyDB=true",
		})
		cmake.build("build")
		sh.run([[cmake --build build --target docs]])
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	local main_files = { "usr/lib/libical*.so.*", "usr/lib/girepository-1.0" }
	if sub == "main" then
		files.keep(main_files)
	elseif sub == "dev" then
		files.remove(main_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "docs" then
		sh.run([[
			install -d "$ROOT/usr/share/doc/libical"
			cp -r build/apidocs/html "$ROOT/usr/share/doc/libical/"
		]])
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/LICENSES/LGPL-2.1-only.txt")
	zlicense(src .. "/LICENSES/MPL-2.0.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's test suite, as Arch Linux runs it, but for libical-glib's
		-- Python tests: they need @main/python/pygobject, which is built
		-- after this (put them back, with it in the test dependencies, in
		-- the history rewrite's second pass).
		cmake.test("build", { "-E", "^libical-glib-" })
		sh.run([[
			# Upstream's SONAMEs carry the minor version.
			readelf -d "$ROOT/usr/lib/libical.so.4.0" | grep -q 'SONAME.*libical.so.4.0'
			test -e "$ROOT/usr/lib/libicalvcal.so.4.0"
			test -e "$ROOT/usr/lib/libical-glib.so.4.0"
			ls "$ROOT"/usr/lib/girepository-1.0/ICalGLib-*.typelib >/dev/null
		]])
	elseif sub == "dev" then
		-- A program built against the staged headers parses an event.
		sh.run([[
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libical libical-glib
			ls "$ROOT"/usr/share/gir-1.0/ICalGLib-*.gir >/dev/null
			test -s "$ROOT/usr/share/vala/vapi/libical-glib.vapi"
			cat > libical-test.c <<'C'
#include <string.h>
#include <libical/ical.h>
int main(void)
{
	icalcomponent *c = icalparser_parse_string(
		"BEGIN:VEVENT\r\nUID:zoi-1\r\nSUMMARY:Test\r\nEND:VEVENT\r\n");
	int ok = c && strcmp(icalcomponent_get_summary(c), "Test") == 0;
	icalcomponent_free(c);
	return ok ? 0 : 1;
}
C
			gcc -I"$ROOT/usr/include" libical-test.c -o libical-test -Lbuild/lib -lical
			LD_LIBRARY_PATH="$PWD/build/lib" ./libical-test
		]])
	elseif sub == "docs" then
		sh.run([[
			test -f "$ROOT/usr/share/doc/libical-glib/index.html"
			test -f "$ROOT/usr/share/doc/libical/html/index.html"
		]])
	end
	return true
end
