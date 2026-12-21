local version = ZOI.VERSION or "20190702"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; matches Alpine Linux's sha512sums (Arch
-- Linux pins it by sha256). Upstream publishes no signature.
local sha512 =
	"0a4cb89e8e63399f7df069e2862ccd05308b7652bf4ab74372842f66bcc60776399e0eaf979a7b7e31436b5e6913fe5b0a6949549d8c82ebd06e0629b106e85f"

-- The reference C implementation of the Argon2 password hash (LibreOffice
-- uses it for ODF password protection, cryptsetup and others can too),
-- as Arch Linux builds it: upstream's Makefile with the portable code
-- (OPTTARGET=none, no -march=native), the library in /usr/lib, the
-- argon2 command, upstream's tests.
--
-- main: libargon2.so.1 and the argon2 command
-- dev:  the header, .so link and pkg-config file

metadata({
	name = "argon2",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Argon2 password-hashing function (reference C implementation)",
	website = "https://github.com/P-H-C/phc-winner-argon2",
	git = "https://github.com/P-H-C/phc-winner-argon2",
	license = "Apache-2.0 OR CC0-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniel Dinu, Dmitry Khovratovich, Jean-Philippe Aumasson and Samuel Neves",
		website = "https://github.com/P-H-C/phc-winner-argon2",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "argon2" },
		dev = {},
	},
	sub_provides = {
		main = { "libargon2.so" },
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
			libs = { "libargon2.so.1" },
			commands = { "argon2" },
			hints = { dnf = "libargon2", pacman = "argon2", apt = "libargon2-1" },
		},
	},
	tags = { "c", "cli", "library", "cryptography", "password" },
	sources = {
		{
			url = "https://github.com/P-H-C/phc-winner-argon2/archive/" .. version .. ".tar.gz",
			name = "argon2-" .. version .. ".tar.gz",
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
					"zoi:@main/argon2",
				},
			},
		},
	},
})

local src = "phc-winner-argon2-" .. version
local dev_files = { "usr/include", "usr/lib/libargon2.so", "usr/lib/pkgconfig" }
-- Arch Linux's make variables, for every step.
local make_vars = [[ARGON2_VERSION="$VER" OPTTARGET=none LIBRARY_REL=lib]]

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC" ]] .. make_vars, { SRC = src, VER = version })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[make -C "$SRC" ]] .. make_vars .. [[ DESTDIR="$ROOT" install]], { SRC = src, VER = version })
	-- The static library is not shipped (as other Zoidberg libraries).
	files.remove({ "usr/lib/libargon2.a" })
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
		-- Upstream's tests (make test, as Arch Linux's check(): the
		-- reference test vectors), then the staged command hashing a
		-- password into the encoded form.
		main = [[
			make -C "$SRC" ]] .. make_vars .. [[ test
			printf password | LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/argon2" somesalt -id -t 2 -m 16 -p 4 -e |
				grep -q '^\$argon2id\$v=19\$m=65536,t=2,p=4\$c29tZXNhbHQ\$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/argon2.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libargon2
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
