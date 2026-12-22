local version = ZOI.VERSION or "2026.1"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v2026.1 tag, pinned by hash; it matches Alpine
-- Linux's APKBUILD (sha512). Upstream publishes no signature. This is the
-- release Alpine Linux builds with glslang 1.4.341.0 and spirv-tools
-- 1.4.357.0 (Arch Linux is a release ahead, on the next Vulkan SDK).
local sha512 =
	"b8758884d5cd67f5536f30838295e618544df38e3ca3e2b1379757bc57464d333c3263c5fd19e5b4a735284fde7c3d4de9075a414691b2e86ba069bcff2cd616"

-- As Arch Linux: libshaderc_shared and glslc, built against the system's
-- glslang, SPIRV-Tools and SPIRV-Headers (the bundled third_party
-- directory and the examples are dropped), the version string glslc
-- prints written from those packages, upstream's tests skipped (they need
-- googletest), glslc(1) from its AsciiDoc README, and without the static
-- library's pkg-config file.

metadata({
	name = "shaderc",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Collection of tools, libraries and tests for shader compilation",
	website = "https://github.com/google/shaderc",
	git = "https://github.com/google/shaderc",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google",
		website = "https://github.com/google/shaderc",
	},
	bins = { "glslc" },
	provides = { "libshaderc_shared.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libshaderc_shared.so.1" },
		commands = { "glslc" },
		hints = { dnf = "libshaderc", pacman = "shaderc", apt = "libshaderc1" },
	},
	tags = { "c++", "library", "cli", "glsl", "spirv", "vulkan", "graphics" },
	sources = {
		{
			url = "https://github.com/google/shaderc/archive/v" .. version .. ".tar.gz",
			name = "shaderc-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoctor",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/glslang",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/sed",
					"zoi:@core/spirv-headers",
					"zoi:@core/spirv-tools",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/glslang",
			"zoi:@core/spirv-tools",
		},
	},
})

local src = "shaderc-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			sed '/examples/d;/third_party/d' -i CMakeLists.txt
			sed '/build-version/d' -i glslc/CMakeLists.txt
			spirv="$(pkg-config --modversion SPIRV-Tools-shared)"
			glslang="$(glslangValidator --version | sed -n 's/^Glslang Version: *//p' | head -1)"
			printf '"%s\\n"\n"spirv-tools %s\\n"\n"glslang %s\\n"\n' "shaderc v$VER" "$spirv" "$glslang" \
				> glslc/src/build-version.inc
		]],
			{ SRC = src, VER = version }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=Release \
				-DSHADERC_SKIP_TESTS=ON \
				-DPYTHON_EXECUTABLE=python3 \
				-Dglslang_SOURCE_DIR=/usr/include/glslang
			cmake --build build -j"$(nproc)"
			asciidoctor -b manpage "$SRC/glslc/README.asciidoc" -o build/glslc.1
		]],
			{ SRC = src }
		)
	end)
end

function package()
	sh.run([[
		DESTDIR="$ROOT" cmake --install build
		install -Dm644 build/glslc.1 -t "$ROOT/usr/share/man/man1"
		rm "$ROOT/usr/lib/pkgconfig/shaderc_static.pc"
	]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged glslc compiles a fragment shader to valid SPIR-V.
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		w="$(mktemp -d "$PWD/shaderc-test.XXXXXX")"
		printf '#version 450\nlayout(location = 0) out vec4 c;\nvoid main() { c = vec4(1.0); }\n' > "$w/t.frag"
		"$ROOT/usr/bin/glslc" "$w/t.frag" -o "$w/t.spv"
		spirv-val "$w/t.spv"
		"$ROOT/usr/bin/glslc" --version | grep -qF "v$VER"
		test -e "$ROOT/usr/lib/libshaderc_shared.so.1"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" shaderc
		ls "$ROOT"/usr/share/man/man1/glslc.1* >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
