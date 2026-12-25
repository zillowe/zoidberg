local version = ZOI.VERSION or "5.8.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Gentoo's Manifest
-- (app-text/htmltidy). Upstream signs nothing.
--
-- Fedora's hash (22eb063f...) is another one because upstream moved the tag
-- on 16 July 2021, before the release, from commit dfad11541738 to
-- 1ca37471b48a, and Fedora had already fetched the first. The three commits
-- between change CI, macOS packaging and a Cygwin check, nothing for Linux.
local sha512 =
	"f352165bdda5d1fca7bba3365560b64d6f70a4e010821cd246cde43bed5c23cea3408d461d3f889110fd35ec9b68aa2b4e95412b07775eb852b7ee1745007a44"

-- HTML Tidy (tidy-html5), as Arch Linux and Fedora build it: the program
-- linked with the shared library, and the compatibility headers (buffio.h,
-- platform.h) for programs written for the old HTML Tidy. The static
-- library is left out, as in Fedora. PHP's tidy extension uses it.
--   main: the program and the library
--   dev:  the headers, the .so link and the pkg-config file

metadata({
	name = "tidy",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Checks, corrects and pretty-prints HTML and XML",
	website = "https://www.html-tidy.org/",
	git = "https://github.com/htacg/tidy-html5",
	license = "HTMLTIDY",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The HTML Tidy Advocacy Community Group",
		website = "https://www.html-tidy.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "tidy" },
		dev = {},
	},
	sub_provides = {
		main = { "libtidy.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
			commands = { "tidy" },
			libs = { "libtidy.so.58" },
			hints = { dnf = "tidy", pacman = "tidy", apt = "tidy" },
		},
	},
	tags = { "c", "cli", "library", "html", "xml" },
	sources = {
		{
			url = "https://github.com/htacg/tidy-html5/archive/refs/tags/" .. version .. ".tar.gz",
			name = "tidy-html5-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					-- xsltproc, for the manual page
					"zoi:@core/libxslt",
					"zoi:@core/ninja",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/pkgconf",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/tidy",
				},
			},
		},
	},
})

local src = "tidy-html5-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libtidy.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- Upstream asks for CMake 2.8.12, which CMake 4 refuses.
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
			"-DTIDY_COMPAT_HEADERS=ON",
			"-DTIDY_CONSOLE_SHARED=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	files.remove({ "usr/lib/libtidy.a" })
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/README/LICENSE.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged program corrects a page (it exits with 1 when it only
		-- had warnings).
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/tidy" -v | grep -qF "$VER"
			rc=0
			printf '<title>x</title><p>one<p>two' > tidy-in.html
			"$ROOT/usr/bin/tidy" -q -o tidy-out.html tidy-in.html || rc=$?
			test "$rc" -le 1
			test "$(grep -c '</p>' tidy-out.html)" = 2
			readelf -d "$ROOT/usr/lib/libtidy.so.$VER" | grep -q 'SONAME.*libtidy\.so\.58'
			ls "$ROOT"/usr/share/man/man1/tidy.1*
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/tidy.h"
			test -f "$ROOT/usr/include/tidybuffio.h"
			test -e "$ROOT/usr/include/buffio.h"
			test -L "$ROOT/usr/lib/libtidy.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion tidy)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
