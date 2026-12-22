local version = ZOI.VERSION or "1.2.7"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (the GitHub release asset), pinned by
-- Fedora's sources file (sha512); Arch Linux pins the same file by
-- sha256. Upstream publishes no signature.
local sha512 =
	"2ebbe780d98b4dcaf4e89873e323ab23554f5091dc31da1cbeaf8c8e725f664c2d4c900e52cf4f7fc49b131aecf8d73abfb66232c75d3a5706d8325d038ab0b4"

-- MyThes, the thesaurus library of LibreOffice (Arch Linux's libmythes),
-- built as Arch builds it: no static library, libtool linking
-- --as-needed, th_gen_idx.pl (the index generator thesaurus packages use,
-- hence Perl at run time), upstream's tests and Arch's runs of the
-- example program on the bundled thesaurus and morphology samples.
--
-- main: libmythes-1.2 and th_gen_idx.pl
-- dev:  the header, .so link and pkg-config file

metadata({
	name = "mythes",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Simple thesaurus library",
	website = "https://github.com/hunspell/mythes",
	git = "https://github.com/hunspell/mythes",
	license = "BSD-3-Clause-Modification AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kevin B. Hendricks and the Hunspell developers",
		website = "https://github.com/hunspell/mythes",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "th_gen_idx.pl" },
		dev = {},
	},
	sub_provides = {
		main = { "libmythes-1.2.so" },
		dev = {},
	},
	-- Arch Linux's name for it.
	provides = { "libmythes" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libmythes-1.2.so.0" },
			hints = { dnf = "mythes", pacman = "libmythes", apt = "libmythes-1.2-0" },
		},
	},
	tags = { "cpp", "library", "thesaurus", "text" },
	sources = {
		{
			url = "https://github.com/hunspell/mythes/releases/download/v"
				.. version
				.. "/mythes-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/hunspell:dev",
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
					-- th_gen_idx.pl
					"zoi:@core/perl",
				},
			},
			dev = {
				required = {
					"zoi:@main/mythes",
				},
			},
		},
	},
})

local src = "mythes-" .. version
local dev_files = { "usr/include", "usr/lib/libmythes-1.2.so", "usr/lib/pkgconfig" }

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

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- As Arch Linux's check(): upstream's tests, then the example
		-- program looking words up in the bundled thesaurus, and with
		-- Hunspell's morphology; then the staged index generator.
		main = [[
			make -C "$SRC" check
			cd "$SRC"
			./example th_en_US_new.idx th_en_US_new.dat checkme.lst
			./example morph.idx morph.dat morph.lst morph.aff morph.dic
			printf 'UTF-8\nword|1\n(noun)|term\n' | "$ROOT/usr/bin/th_gen_idx.pl" | grep -q '^word|'
		]],
		dev = [[
			test -f "$ROOT/usr/include/mythes.hxx"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" mythes
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
