local version = ZOI.VERSION or "3.0.2.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v3.0.0d tag, as Arch Linux downloads it (Arch
-- Linux calls this release 3.0.2.0); the hash matches Arch Linux's PKGBUILD
-- (sha256: Fedora still packages 2.2.7). Upstream signs nothing.
local sha256 = "99f6db36d3fff6c99acd21d4c6096176d4ac8785eab319d0faf77ad995b8b7c5"

-- Discount, David Parsons' Markdown implementation in C, as Arch Linux
-- builds it: the shared libmarkdown with all the extensions on (fenced code
-- blocks, tables, footnotes, ...), the markdown, mkd2html, makepage and
-- theme programs and the manual pages. Plasma Discover renders application
-- descriptions with it. Upstream's own test suite (make test) runs in
-- test().
--   main: the library and programs
--   dev:  the header, .so link and pkg-config file

metadata({
	name = "discount",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A Markdown implementation written in C",
	website = "https://www.pell.portland.or.us/~orc/Code/discount/",
	git = "https://github.com/Orc/discount",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Loren Parsons",
		website = "https://www.pell.portland.or.us/~orc/Code/discount/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "makepage", "markdown", "mkd2html", "theme" },
		dev = {},
	},
	sub_provides = {
		main = { "libmarkdown.so" },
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
			libs = { "libmarkdown.so.3" },
			hints = { dnf = "libmarkdown", pacman = "discount", apt = "libmarkdown2" },
		},
	},
	tags = { "markdown", "library", "cli", "text" },
	sources = {
		{
			url = "https://github.com/Orc/discount/archive/v" .. version .. ".tar.gz",
			name = "discount-" .. version .. ".tar.gz",
			sha256 = sha256,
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
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/discount",
				},
			},
		},
	},
})

local src = "discount-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libmarkdown.so",
	"usr/lib/pkgconfig",
	"usr/share/man/man3",
}

function build()
	once.run("built", function()
		-- Upstream's own configure script (not autoconf), with Arch Linux's
		-- options.
		sh.run(
			[[
			cd "$SRC"
			./configure.sh \
				--prefix=/usr \
				--enable-all-features \
				--with-fenced-code \
				--shared
			make
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- As Arch Linux: ldconfig only creates the links in the staged root.
	sh.run(
		[[
		cd "$SRC"
		sed -e 's|/sbin/ldconfig|/sbin/ldconfig -n|' -i librarian.sh
		make DESTDIR="$ROOT" install.everything
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYRIGHT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's test suite, then the staged library and program.
		main = [[
			make -C "$SRC" test
			test -e "$ROOT/usr/lib/libmarkdown.so.3"
			readelf -d "$ROOT/usr/bin/markdown" | grep -q 'libmarkdown\.so\.3'
			printf '# Title\n\n*text*\n' |
				LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/markdown" |
				grep -q '<h1>Title</h1>'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/mkdio.h"
			test -L "$ROOT/usr/lib/libmarkdown.so"
			test -f "$ROOT/usr/lib/pkgconfig/libmarkdown.pc"
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
