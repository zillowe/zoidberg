local version = ZOI.VERSION or "26.12.11"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the v26.12.11 tag; the hash matches Fedora's sources
-- file (SHA512). Arch Linux builds the same tag from git. Upstream signs
-- nothing.
local sha512 =
	"41d267e41cf1db644ff1de13b370a57cc2241198ecd2044146d5e431f1fa9036d6c2b158c19526c8510c3aa9752e62b627d1499c12cf9b5af01ddd36bfc419d9"

-- FlatBuffers, Google's memory-efficient serialization library, as Arch
-- Linux's flatbuffers and python-flatbuffers build it from one tree: the
-- flatc schema compiler, the shared libflatbuffers (no static library, as
-- in Arch Linux) with the headers, CMake package and pkg-config file, and
-- the Python runtime module built as a wheel. Arch Linux strips -Werror
-- with sed; the only one upstream sets outside its strict mode is
-- -Werror=unused-parameter, turned back into a warning here with a flag.
-- Upstream's C++ tests do not run out of source (upstream issue 7282:
-- Arch Linux ignores their failure), so they are not built; test()
-- compiles a schema with the staged flatc and round-trips a buffer in C++
-- and in Python. ONNX Runtime (@main/onnxruntime) uses the library, the
-- compiler and the Python module.
-- Split into main (flatc and libflatbuffers.so.26.12.11), dev (headers,
-- .so link, CMake and pkg-config files) and python (the flatbuffers
-- module).

metadata({
	name = "flatbuffers",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Memory efficient serialization library, with the flatc schema compiler",
	website = "https://flatbuffers.dev/",
	git = "https://github.com/google/flatbuffers",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google LLC and the FlatBuffers contributors",
		website = "https://github.com/google/flatbuffers",
	},
	sub_packages = { "main", "dev", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = { "flatc" },
		dev = {},
		python = {},
	},
	sub_provides = {
		main = { "libflatbuffers.so" },
		dev = {},
		python = {},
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
			commands = { "flatc" },
			hints = { dnf = "flatbuffers-compiler", pacman = "flatbuffers", apt = "flatbuffers-compiler" },
		},
		python = {
			hints = { dnf = "python3-flatbuffers", pacman = "python-flatbuffers", apt = "python3-flatbuffers" },
		},
	},
	tags = { "c++", "python", "library", "serialization", "compiler" },
	sources = {
		{
			url = "https://github.com/google/flatbuffers/archive/v" .. version .. "/flatbuffers-" .. version .. ".tar.gz",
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
					"zoi:@core/ninja",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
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
					"zoi:@main/flatbuffers",
				},
			},
			python = {
				required = {
					"zoi:@core/python",
				},
				optional = {
					"zoi:@main/python/numpy: for reading vectors as NumPy arrays",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/pkgconf",
		},
	},
})

local src = "flatbuffers-" .. version
local python_files = { "usr/lib/python*" }
local dev_files = {
	"usr/include",
	"usr/lib/libflatbuffers.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_CXX_FLAGS_INIT=-Wno-error=unused-parameter",
			"-DFLATBUFFERS_BUILD_FLATLIB=OFF",
			"-DFLATBUFFERS_BUILD_SHAREDLIB=ON",
			"-DFLATBUFFERS_BUILD_TESTS=OFF",
		})
		cmake.build("build")
		python.build(src .. "/python")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "python" then
		python.install(src .. "/python")
	else
		cmake.install("build")
		if sub == "main" then
			files.remove(dev_files)
			zdoc(src .. "/README.md")
		elseif sub == "dev" then
			files.keep(dev_files)
		end
	end

	zlicense(src .. "/LICENSE")
end

local schema = [[
namespace zoi;
table Pkg { name: string; revision: int; deps: [string]; }
root_type Pkg;
]]

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- flatc compiles a schema to C++, and a program built against the
		-- source tree's headers and the staged library round-trips a buffer.
		main = [=[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/flatc" --version | grep -q "$VER"
			t="$(mktemp -d)"
			printf '%s' "$SCHEMA" > "$t/pkg.fbs"
			"$ROOT/usr/bin/flatc" --cpp -o "$t" "$t/pkg.fbs"
			cat > "$t/t.cpp" <<'CPP'
#include "pkg_generated.h"
#include <flatbuffers/idl.h>
#include <vector>
#include <string>
int main()
{
	flatbuffers::FlatBufferBuilder b;
	std::vector<std::string> names{ "glibc", "zlib" };
	auto deps = b.CreateVectorOfStrings(names);
	b.Finish(zoi::CreatePkg(b, b.CreateString("zoi"), 3, deps));
	flatbuffers::Verifier v(b.GetBufferPointer(), b.GetSize());
	if (!zoi::VerifyPkgBuffer(v))
		return 1;
	auto p = zoi::GetPkg(b.GetBufferPointer());
	if (p->name()->str() != "zoi" || p->revision() != 3 || p->deps()->size() != 2)
		return 2;
	flatbuffers::Parser parser;
	return parser.Parse("table T { a: int; } root_type T;") ? 0 : 3;
}
CPP
			g++ -std=c++17 -I"$t" -I"$SRC/include" "$t/t.cpp" -o "$t/t" "$ROOT"/usr/lib/libflatbuffers.so.*
			"$t/t"
			rm -r "$t"
		]=],
		dev = [[
			test -f "$ROOT/usr/include/flatbuffers/flatbuffers.h"
			test -f "$ROOT/usr/lib/cmake/flatbuffers/flatbuffers-config.cmake"
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists flatbuffers
		]],
		-- Python code generated by the build tree's flatc reads back a
		-- buffer built with the staged module.
		python = [=[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			t="$(mktemp -d)"
			printf '%s' "$SCHEMA" > "$t/pkg.fbs"
			build/flatc --python -o "$t" "$t/pkg.fbs"
			cd "$t"
			PYTHONPATH="$site:$t" python3 - "$VER" <<'PY'
import sys
import flatbuffers
from zoi import Pkg
assert flatbuffers.__version__ == sys.argv[1], flatbuffers.__version__
b = flatbuffers.Builder(0)
name = b.CreateString("zoi")
Pkg.Start(b)
Pkg.AddName(b, name)
Pkg.AddRevision(b, 3)
b.Finish(Pkg.End(b))
p = Pkg.Pkg.GetRootAs(b.Output(), 0)
assert p.Name() == b"zoi" and p.Revision() == 3
PY
			cd - >/dev/null
			rm -r "$t"
		]=],
	}
	sh.run(checks[sub], { SRC = src, VER = version, SCHEMA = schema })
	return true
end
