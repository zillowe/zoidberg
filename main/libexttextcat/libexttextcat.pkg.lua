local version = ZOI.VERSION or "3.4.9"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (sha512); Arch Linux pins the same
-- tarball by sha256. Upstream publishes no signature.
local sha512 =
	"95dda4da6fa584b91d9c5f14b29d8b988c540359b9deaeccce022656f8a9f04cd6a3d6d7cadb9d5f302c8cb9ee2ce29bc4ca073aa9f5ded9d5d009ee7ae1a26c"

-- N-gram text categorization (LibreOffice's language guessing), with
-- the language fingerprints, as Arch Linux builds it: the build system
-- regenerated. Upstream's tests run here (Arch runs none).
--
-- main: libexttextcat-2.0, the createfp tool and the fingerprints
-- dev:  the headers, .so link, pkg-config file and Vala API file

metadata({
	name = "libexttextcat",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "N-gram based text categorization library, for language guessing",
	website = "https://wiki.documentfoundation.org/Libexttextcat",
	git = "https://git.libreoffice.org/libexttextcat",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Document Foundation",
		website = "https://wiki.documentfoundation.org/Libexttextcat",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "createfp" },
		dev = {},
	},
	sub_provides = {
		main = { "libexttextcat-2.0.so" },
		dev = {},
	},
	-- As Arch Linux: the successor of libtextcat.
	provides = { "libtextcat" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libexttextcat-2.0.so.1" },
			hints = { dnf = "libexttextcat", pacman = "libexttextcat", apt = "libexttextcat-2.0-0" },
		},
	},
	tags = { "c", "library", "text", "language-detection" },
	sources = {
		{
			url = "https://dev-www.libreoffice.org/src/libexttextcat-" .. version .. ".tar.xz",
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
					"zoi:@core/pkgconf",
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
					"zoi:@main/libexttextcat",
				},
			},
		},
	},
})

local src = "libexttextcat-" .. version
local dev_files = { "usr/include", "usr/lib/libexttextcat-2.0.so", "usr/lib/pkgconfig", "usr/share/vala" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -vfi]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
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
		-- Upstream's tests (language guessing on sample texts), then the
		-- staged fingerprints and createfp making a fingerprint of a text.
		main = [[
			make -C "$SRC" check
			test -s "$ROOT/usr/share/libexttextcat/en.lm"
			test -s "$ROOT/usr/share/libexttextcat/fpdb.conf"
			echo 'the quick brown fox jumps over the lazy dog' |
				LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/createfp" | grep -q '[0-9]'
		]],
		dev = [[
			test -f "$ROOT/usr/include/libexttextcat/textcat.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libexttextcat)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
