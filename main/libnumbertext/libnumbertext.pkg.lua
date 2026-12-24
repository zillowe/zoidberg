local version = ZOI.VERSION or "1.0.11"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (the GitHub release asset), pinned by
-- Fedora's sources file (sha512). Upstream publishes no signature; Arch
-- Linux builds GitHub's archive of the tag, pinned by sha256.
local sha512 =
	"0c4d2b98d8cef46a2c51c4265f96ac2af6e58d3b8e63e7b6a40134e86d1dc7bec38e048abf227d1ebad7774ba8a6d68a1fac464739914b2d14786c309819c836"

-- Number to number name and money text conversion (LibreOffice's
-- NUMBERTEXT and MONEYTEXT functions and number formats), with the
-- language modules (Soros programs), as Arch Linux builds it: the build
-- system regenerated, upstream's tests (make -k check, as Arch).
--
-- main: libnumbertext-1.0, the spellout tool and the language modules
-- dev:  the headers, .so link and pkg-config file

metadata({
	name = "libnumbertext",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Number to number name and money text conversion library",
	website = "https://numbertext.github.io/",
	git = "https://github.com/Numbertext/libnumbertext",
	license = "(LGPL-3.0-or-later OR BSD-3-Clause) AND (LGPL-3.0-or-later OR CC-BY-SA-3.0)",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "László Németh",
		website = "https://numbertext.github.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "spellout" },
		dev = {},
	},
	sub_provides = {
		main = { "libnumbertext-1.0.so" },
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
			libs = { "libnumbertext-1.0.so.0" },
			commands = { "spellout" },
			hints = { dnf = "libnumbertext", pacman = "libnumbertext", apt = "libnumbertext-1.0-0" },
		},
	},
	tags = { "cpp", "library", "text", "localization" },
	sources = {
		{
			url = "https://github.com/Numbertext/libnumbertext/releases/download/"
				.. version
				.. "/libnumbertext-"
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
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libnumbertext",
				},
			},
		},
	},
})

local src = "libnumbertext-" .. version
local dev_files = { "usr/include", "usr/lib/libnumbertext-1.0.so", "usr/lib/pkgconfig" }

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

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make -k check, as Arch Linux's check()), then
		-- the staged spellout spelling a number with the staged English
		-- module (it looks in the current directory first).
		main = [[
			make -C "$SRC" -k check
			bin="$ROOT/usr/bin/spellout"
			lib="$ROOT/usr/lib"
			cd "$ROOT/usr/share/libnumbertext"
			LD_LIBRARY_PATH="$lib" "$bin" -l en 42 | grep -qx 'forty-two'
		]],
		dev = [[
			test -f "$ROOT/usr/include/libnumbertext/Numbertext.hxx"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libnumbertext)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
