local version = ZOI.VERSION or "37.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset of v37.0); the hash is
-- the sha256 digest GitHub publishes for that asset in the release's
-- metadata (no distribution lists 37.0 from a tarball: Arch Linux builds
-- the git tag). Upstream does not sign it.
local sha256 = "d754516f16e6b7ebe8a7bb7584e58660732cfff9e26a06d559153d72ed52467d"

-- Protocol Buffers for C++: libprotobuf, libprotobuf-lite, libprotoc and
-- the protoc compiler (libphonenumber for evolution-data-server, protobuf-c
-- for libshumate's vector maps, KDE and Qt components), built as Arch
-- Linux's protobuf with CMake: shared libraries on the system Abseil and
-- zlib, Arch's patch for CMake's build type None (patches/), and the Emacs
-- and Vim syntax files; upstream's tests (on the system GoogleTest) run in
-- test() as Arch runs them.
-- Left off: Arch's python-protobuf (built with Bazel, not packaged) and
-- ruby-google-protobuf.
-- Split into main (the libraries and protoc), dev (headers, .so links,
-- pkg-config and CMake files) and editors (the Emacs mode and Vim syntax).

metadata({
	name = "protobuf",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Protocol Buffers - Google's data interchange format",
	website = "https://protobuf.dev/",
	git = "https://github.com/protocolbuffers/protobuf",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google LLC and the Protocol Buffers contributors",
		website = "https://github.com/protocolbuffers/protobuf",
	},
	sub_packages = { "main", "dev", "editors" },
	main_subs = { "main" },
	sub_bins = {
		main = { "protoc" },
		dev = {},
		editors = {},
	},
	sub_provides = {
		main = { "libprotobuf.so", "libprotobuf-lite.so", "libprotoc.so" },
		dev = {},
		editors = {},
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
			commands = { "protoc" },
			hints = { dnf = "protobuf", pacman = "protobuf", apt = "protobuf-compiler" },
		},
	},
	tags = { "c++", "library", "serialization", "compiler" },
	sources = {
		{
			url = "https://github.com/protocolbuffers/protobuf/releases/download/v"
				.. version
				.. "/protobuf-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/gtest:dev",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/zlib",
					"zoi:@main/abseil-cpp:dev",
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
					"zoi:@core/zlib",
					"zoi:@main/abseil-cpp",
				},
			},
			dev = {
				required = {
					"zoi:@main/abseil-cpp:dev",
					"zoi:@main/protobuf",
				},
			},
			editors = {},
		},
	},
})

local src = "protobuf-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libprotobuf.so",
	"usr/lib/libprotobuf-lite.so",
	"usr/lib/libprotoc.so",
	"usr/lib/pkgconfig",
}
local editors_files = { "usr/share/emacs", "usr/share/vim" }

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/protobuf-fix-build-type-none.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- Arch Linux builds with -ffat-lto-objects and without LTO.
		sh.run(
			[[
			cmake -S "$SRC" -B build -G Ninja -W no-dev \
				-DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=None \
				-DCMAKE_C_FLAGS="${CFLAGS:-} -ffat-lto-objects" \
				-DCMAKE_CXX_FLAGS="${CXXFLAGS:-} -ffat-lto-objects" \
				-Dprotobuf_BUILD_SHARED_LIBS=ON \
				-Dprotobuf_USE_EXTERNAL_GTEST=ON \
				-Dprotobuf_LOCAL_DEPENDENCIES_ONLY=ON
		]],
			{ SRC = src }
		)
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	sh.run(
		[[
		install -Dm644 "$SRC/editors/protobuf-mode.el" -t "$ROOT/usr/share/emacs/site-lisp/"
		install -Dm644 "$SRC/editors/proto.vim" -t "$ROOT/usr/share/vim/vimfiles/syntax/"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
		files.remove(editors_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "editors" then
		files.keep(editors_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, as Arch Linux runs them; then the staged protoc
		-- compiles a message to C++ and a descriptor set.
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			for l in protobuf protobuf-lite protoc; do ls "$ROOT"/usr/lib/lib$l.so.* >/dev/null; done
			"$ROOT/usr/bin/protoc" --version | grep -q "$VER"
			mkdir -p proto-out
			printf 'syntax = "proto3";\npackage zoi;\nmessage Pkg { string name = 1; int32 rev = 2; }\n' > zoi.proto
			"$ROOT/usr/bin/protoc" --cpp_out=proto-out --descriptor_set_out=proto-out/zoi.pb zoi.proto
			test -s proto-out/zoi.pb.h && test -s proto-out/zoi.pb.cc && test -s proto-out/zoi.pb
		]],
		dev = [[
			test -f "$ROOT/usr/include/google/protobuf/message.h"
			# One at a time: they conflict with each other.
			for l in protobuf protobuf-lite; do
				pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists --print-errors "$l"
			done
			test -f "$ROOT/usr/lib/cmake/protobuf/protobuf-config.cmake"
		]],
		editors = [[
			test -f "$ROOT/usr/share/emacs/site-lisp/protobuf-mode.el"
			test -f "$ROOT/usr/share/vim/vimfiles/syntax/proto.vim"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
