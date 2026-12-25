local version = ZOI.VERSION or "3.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Releases are not signed. The hash matches Fedora's sources file
-- (sha512) for the release tarball; Arch Linux builds the same tag from
-- git.
local sha512 =
	"9f174f32ff24792359a77491f946058db921006cae2851998f4dd33adc5c8d550ad29577fe7bad71d891d6437d88e1af667df68b2f946aab340892a53d57c8c0"

-- As Arch Linux: the ABI analysis library and its tools (abidiff, abidw,
-- abicompat, abipkgdiff, ...), with CTF support from binutils' libctf, the
-- bash completions and the man pages (Sphinx); no HTML manual or API
-- documentation (Doxygen). efivar's ABI check (Rocky Linux's `make
-- abicheck`) runs abidiff. Fedora's fedabipkgdiff man page is dropped, as
-- Arch. Split as Fedora: main has the tools and the library, dev the
-- headers, .so link and pkg-config file.

metadata({
	name = "libabigail",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "ABI Generic Analysis and Instrumentation Library",
	website = "https://sourceware.org/libabigail/",
	git = "https://sourceware.org/git/libabigail.git",
	license = "Apache-2.0 WITH LLVM-exception",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dodji Seketeli and the libabigail contributors",
		website = "https://sourceware.org/libabigail/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "abicompat", "abidiff", "abidw", "abilint", "abipkgdiff", "kmidiff" },
		dev = {},
	},
	sub_provides = {
		main = { "libabigail.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	-- Its test suite compares many binaries' ABI representations.
	ci = { timeout = "3h" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "abidiff" },
			libs = { "libabigail.so.11" },
			hints = { dnf = "libabigail", pacman = "libabigail", apt = "abigail-tools" },
		},
		dev = {
			hints = { dnf = "libabigail-devel", pacman = "libabigail", apt = "libabigail-dev" },
		},
	},
	tags = { "c++", "cli", "library", "abi", "elf", "debugging" },
	sources = {
		{
			url = {
				"https://sourceware.org/pub/libabigail/libabigail-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/sourceware/libabigail/libabigail-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/elfutils",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/gcc",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/sphinx",
					"zoi:@core/xxhash",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					-- libctf
					"zoi:@core/binutils",
					"zoi:@core/elfutils",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/gcc:libatomic",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/xxhash",
					"zoi:@core/xz",
				},
			},
			dev = {
				required = {
					"zoi:@core/libabigail",
					"zoi:@core/libxml2",
				},
			},
		},
	},
})

local src = "libabigail-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--enable-bash-completion",
			"--disable-manual",
			"--disable-apidoc",
			"--disable-static",
		})
		autotools.make(src)
		-- The man pages (Sphinx), as Arch Linux.
		sh.run([[make -C "$SRC/doc/manuals" man]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		-- The man pages and bash completions, as Arch Linux installs them.
		sh.run(
			[[
			cd "$SRC/doc/manuals/man"
			for page in *.[1-9]; do
				[ "$page" = fedabipkgdiff.1 ] && continue
				install -Dm644 "$page" "$ROOT/usr/share/man/man${page##*.}/$page"
			done
			cd ../../../bash-completion
			install -Dm644 -t "$ROOT/usr/share/bash-completion/completions" \
				abicompat abidiff abidw abilint abipkgdiff
		]],
			{ SRC = src }
		)
		files.remove({ "usr/include", "usr/lib/libabigail.so", "usr/lib/pkgconfig" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libabigail.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's suite, then the staged abidiff tells an ABI change
		-- from no change.
		main = [[
			make -C "$SRC" -j"$(nproc)" check || { cat "$SRC/tests/test-suite.log"; false; }
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/abidiff" --version | grep -q "$VER"
			t="$(mktemp -d)"
			printf 'int f(int a) { return a; }\n' > "$t/v1.c"
			printf 'long f(long a, long b) { return a + b; }\n' > "$t/v2.c"
			gcc -g -shared -fPIC -o "$t/v1.so" "$t/v1.c"
			gcc -g -shared -fPIC -o "$t/v2.so" "$t/v2.c"
			"$ROOT/usr/bin/abidiff" "$t/v1.so" "$t/v1.so"
			if "$ROOT/usr/bin/abidiff" "$t/v1.so" "$t/v2.so"; then exit 1; fi
			"$ROOT/usr/bin/abidw" --out-file "$t/v1.abi" "$t/v1.so"
			grep -q '<abi-corpus' "$t/v1.abi"
			test -f "$ROOT/usr/share/man/man1/abidiff.1"
			rm -r "$t"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libabigail/abg-ir.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libabigail
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
