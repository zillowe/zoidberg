local version = ZOI.VERSION or "5.1.9"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v5.1.9 tag; the hash matches Arch Linux's
-- PKGBUILD and Fedora's sources file (sha512). Upstream signs nothing.
local sha512 =
	"42b00631a15777bcdd65182e9032e99f41064413d9cc5109753b435e60c92dffce495402333aae7f4a3dd67588c9b1a96294d00e212b103a85d60070cb30c7e8"

-- Nuspell, a fast and safe spell checker reading Hunspell dictionaries
-- (one of Enchant's providers, @main/enchant), as Arch Linux builds it:
-- the shared library (ICU) and the nuspell tool, its manual page
-- (@main/pandoc) and the API reference (Doxygen), and upstream's tests
-- (Catch2, as Arch Linux's check()). test() also checks words with the
-- staged tool. Split into main (the library, tool and manual page) and dev
-- (headers, .so link, pkg-config file, CMake package and the API
-- reference).

metadata({
	name = "nuspell",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Fast and safe spellchecking C++ library",
	website = "https://nuspell.github.io/",
	git = "https://github.com/nuspell/nuspell",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dimitrij Mijoski, Sander van Geloven and the Nuspell contributors",
		website = "https://nuspell.github.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "nuspell" },
		dev = {},
	},
	sub_provides = {
		main = { "libnuspell.so" },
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
			libs = { "libnuspell.so.5" },
			commands = { "nuspell" },
			hints = { dnf = "nuspell", pacman = "nuspell", apt = "nuspell" },
		},
	},
	tags = { "c++", "library", "spell-checker", "i18n" },
	sources = {
		{
			url = "https://github.com/nuspell/nuspell/archive/v" .. version .. ".tar.gz",
			name = "nuspell-" .. version .. ".tar.gz",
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
					-- The API reference and the manual page (Arch Linux's
					-- makedepends).
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/icu",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/pandoc",
					-- upstream's tests (Arch Linux's checkdepends)
					"zoi:@core/expat",
					"zoi:@main/catch2",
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
					"zoi:@core/glibc",
					"zoi:@core/icu",
				},
			},
			dev = {
				required = {
					"zoi:@core/icu",
					"zoi:@main/nuspell",
				},
			},
		},
	},
})

local src = "nuspell-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libnuspell.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
	"usr/share/doc",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DBUILD_TOOLS=ON",
			"-DBUILD_DOCS=ON",
			"-DBUILD_TESTING=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING.LESSER")
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()); then misspelt words
		-- found with a small Hunspell-format dictionary.
		main = [[
			ctest --test-dir build --output-on-failure
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			printf 'SET UTF-8\n' > zoi.aff
			printf '2\nhello\nworld\n' > zoi.dic
			out="$(echo 'hello wrold' | "$ROOT/usr/bin/nuspell" -d ./zoi.aff)"
			# The first answer follows the prompt on its line.
			echo "$out" | grep -q '\* OK'
			echo "$out" | grep -q 'Wrong: wrold'

			"$ROOT/usr/bin/nuspell" --version | grep -F "$VER"
			test -f "$ROOT/usr/share/man/man1/nuspell.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/nuspell/dictionary.hxx"
			test -f "$ROOT/usr/share/doc/nuspell/html/index.html"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion nuspell)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
