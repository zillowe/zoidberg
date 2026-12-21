local version = ZOI.VERSION or "0.6.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (the GitHub release asset); the hash is Arch
-- Linux's sha512sums, and the release is checked against its signature,
-- made with Simon Howard's key, which Arch Linux lists (Arch's copy).
local sha512 =
	"250ddd2a2660a1980ceea69ce5dca7006516f8af9b1b5f8077bfd10221ed67be2270218c924bf34c92e624cc5aeb039fab189feb7ec758873e38c26af63fa10e"
local signing_keys = {
	"6D2C117E0310664497AA9546F6C2EE9C23354344", -- Simon Howard
}

-- Lhasa, a free LZH/LHA archive extractor (the lha command, compatible
-- with the non-free LHa for UNIX's) and its decompression library, as Arch
-- Linux builds it. Ark (@main/kde/ark) and Krusader (@main/kde/krusader)
-- run lha for .lha/.lzh archives. Upstream's test suite (make check)
-- extracts its archive collection; test() runs it.
--   main: lha, liblhasa and the manual page
--   dev:  headers, the .so link and the pkg-config file

metadata({
	name = "lhasa",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Free LZH/LHA archive tool",
	website = "https://fragglet.github.io/lhasa/",
	git = "https://github.com/fragglet/lhasa",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Simon Howard",
		website = "https://soulsphere.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "lha" },
		dev = {},
	},
	sub_provides = {
		main = { "liblhasa.so", "lha" },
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
			commands = { "lha" },
			hints = { dnf = "lhasa", pacman = "lhasa", apt = "lhasa" },
		},
	},
	tags = { "archive", "lha", "lzh", "compression", "cli", "library" },
	sources = {
		{
			url = "https://github.com/fragglet/lhasa/releases/download/v"
				.. version
				.. "/lhasa-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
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
					"zoi:@main/lhasa",
				},
			},
		},
	},
})

local src = "lhasa-" .. version
local dev_files = { "usr/include", "usr/lib/liblhasa.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src, {})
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

	zlicense(src .. "/COPYING.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (they extract and list its archive collection
		-- with a test build of lha); then the staged lha, which only
		-- extracts, runs against the staged library and prints its usage
		-- with the version.
		main = [[
			make -C "$SRC" -j"$(nproc)" check
			test -e "$ROOT/usr/lib/liblhasa.so.0"
			readelf -d "$ROOT/usr/bin/lha" | grep -q 'liblhasa.so.0'
			out="$(LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/lha" 2>&1 || true)"
			echo "$out" | grep -q "Lhasa v$VER command line LHA tool"
			ls "$ROOT"/usr/share/man/man1/lha.1* >/dev/null
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/liblhasa-$VER/lhasa.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion liblhasa)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
