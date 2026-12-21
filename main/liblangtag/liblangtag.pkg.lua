local version = ZOI.VERSION or "0.6.8"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"3072527ff6b2030d632d406ff6af854bf136112619d463c189f08a7f56bd68ffceb47fdce54ccee54a0199a017c800e68a78f8d90cc110aa6a81f9ad0a2fa69d"

-- BCP 47 language tags (parsing, matching, canonicalizing), used by
-- LibreOffice and libe-book/libetonyek, as Arch Linux builds it: the
-- GObject wrapper with its introspection data, the LDML extension
-- modules, the IANA registry and CLDR data, upstream's tests.
--
-- main: liblangtag, liblangtag-gobject, the extension modules, the data
--       and the typelib
-- dev:  the headers, .so links, pkg-config files and GIR
-- docs: the gtk-doc reference

metadata({
	name = "liblangtag",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to access and deal with tags for identifying languages (BCP 47)",
	website = "https://gitlab.com/tagoh/liblangtag",
	git = "https://gitlab.com/tagoh/liblangtag",
	license = "LGPL-3.0-or-later OR MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Akira Tagoh",
		website = "https://gitlab.com/tagoh/liblangtag",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "liblangtag.so", "liblangtag-gobject.so" },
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
			libs = { "liblangtag.so.1" },
			hints = { dnf = "liblangtag", pacman = "liblangtag", apt = "liblangtag1" },
		},
	},
	tags = { "c", "library", "localization", "bcp47" },
	sources = {
		{
			-- Upstream's release upload on GitLab (as Arch Linux).
			url = "https://gitlab.com/-/project/74684761/uploads/9f74bd278e6edfbf1093605d38fb7a97/liblangtag-"
				.. version
				.. ".tar.bz2",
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
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gtk-doc",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	test = {
		required = {
			-- Upstream's unit tests use the Check framework.
			"zoi:@core/check",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/liblangtag",
				},
			},
			docs = {},
		},
	},
})

local src = "liblangtag-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/liblangtag.so",
	"usr/lib/liblangtag-gobject.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--enable-introspection", "--enable-gtk-doc" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make check, as Arch Linux's check(): they parse,
		-- match and canonicalize tags against the registry), then the staged
		-- library, extension modules and data.
		main = [[
			make -C "$SRC" check
			test -s "$ROOT/usr/share/liblangtag/language-subtag-registry.xml"
			test -s "$ROOT/usr/lib/girepository-1.0/LangTag-0.6.typelib"
			readelf -d "$ROOT/usr/lib/liblangtag.so.1" | grep -q 'libxml2'
			test -e "$ROOT/usr/lib/liblangtag/liblangtag-ext-ldml-u.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/liblangtag/langtag.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion liblangtag)" = "$VER"
			test -f "$ROOT/usr/share/gir-1.0/LangTag-0.6.gir"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html/liblangtag"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
