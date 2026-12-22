local version = ZOI.VERSION or "1.5.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset), as Arch Linux
-- downloads it; the hash matches Fedora's sources file (sha512), and its
-- sha256 Arch Linux's PKGBUILD. Upstream does not sign it.
local sha512 =
	"78dc72988d7e8232c1b967849aa00939bc05ab7d39b86a8e2af005e38aa4ef4c9b03920d51fb5337399d980e65f35d11bd4742bea745a893ecc909f56a51c9ac"

-- Protocol Buffers for C: the libprotobuf-c runtime (libshumate's vector
-- map tiles, criu, collectd) and the protoc-gen-c plugin with its
-- protoc-c wrapper, built as Arch Linux's protobuf-c with autotools, with
-- Arch's patch for building against protobuf 34 and later (patches/);
-- upstream's tests run in test() as Arch runs them. Split into main (the
-- runtime library), dev (headers, .so link and pkg-config file) and
-- compiler (protoc-gen-c and protoc-c, which link libprotobuf; in Arch's
-- one package).

metadata({
	name = "protobuf-c",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Protocol Buffers implementation in C",
	website = "https://github.com/protobuf-c/protobuf-c",
	git = "https://github.com/protobuf-c/protobuf-c",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dave Benson, Robert Edmonds and the protobuf-c contributors",
		website = "https://github.com/protobuf-c/protobuf-c",
	},
	sub_packages = { "main", "dev", "compiler" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		compiler = { "protoc-c", "protoc-gen-c" },
	},
	sub_provides = {
		main = { "libprotobuf-c.so" },
		dev = {},
		compiler = {},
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
			libs = { "libprotobuf-c.so.1" },
			hints = { dnf = "protobuf-c", pacman = "protobuf-c", apt = "libprotobuf-c1" },
		},
	},
	tags = { "c", "library", "serialization" },
	sources = {
		{
			url = "https://github.com/protobuf-c/protobuf-c/releases/download/v"
				.. version
				.. "/protobuf-c-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/protobuf",
					"zoi:@main/protobuf:dev",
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
					"zoi:@main/protobuf-c",
				},
			},
			compiler = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/abseil-cpp",
					"zoi:@main/protobuf",
				},
			},
		},
	},
})

local src = "protobuf-c-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libprotobuf-c.so",
	"usr/lib/pkgconfig",
}
local compiler_files = { "usr/bin" }

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/protobuf-34-build-fix.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
		files.remove(compiler_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "compiler" then
		files.keep(compiler_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, as Arch Linux runs them (generated code packed
		-- and unpacked with the built library).
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libprotobuf-c.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/protobuf-c/protobuf-c.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libprotobuf-c)" = "$VER"
		]],
		-- The staged plugin generates C code for a message.
		compiler = [[
			printf 'syntax = "proto3";\nmessage Pkg { string name = 1; }\n' > zoi.proto
			protoc --plugin=protoc-gen-c="$ROOT/usr/bin/protoc-gen-c" --c_out=. zoi.proto
			grep -q 'pkg__pack' zoi.pb-c.h
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
