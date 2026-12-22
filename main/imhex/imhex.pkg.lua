local version = ZOI.VERSION or "1.38.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's Full.Sources.tar.gz release asset: the release with every git
-- submodule (the pattern language, libwolv, libromfs, the disassembler
-- library and the bundled third-party code) included, which a tag archive
-- lacks. The hash matches Fedora's sources file (SHA512); the AUR's sha256
-- and GitHub's asset digest agree. Upstream signs nothing.
local sha512 =
	"52c3119a4929bcc30ebfa9147c89a251ad5bf6b2bb793e3a494b2f65eb11c1f166d0a0d92ba1c9a24d4000d3264309788f34754a31e01175eda875181fdaf6dd"
-- ImHex-Patterns at the matching ImHex-v<version> tag (GitHub's archive;
-- upstream publishes no tarball): the patterns, include library, magic
-- files, nodes, themes and YARA rules. The hash matches Fedora's sources
-- file (SHA512).
local patterns_sha512 =
	"4dd70c332f432e1a187260a7c86e17bfc4ed6ad8906ac44844a3d758e0f0ecf42c68e1740b5679745e34f4c0c4de12c992e63c509220c0f86d9a87f56ad47328"

-- ImHex, a hex editor for reverse engineering (pattern language, data
-- processor nodes, disassembler, YARA scanning, diffing, hashes, remote
-- files over SSH), as the AUR's imhex builds it (Arch Linux has it only in
-- the AUR): an offline build with the patterns at the same tag installed
-- in /usr/share/imhex, without the updater, on the system fmt,
-- nlohmann-json, LLVM's demangler and Capstone; also on the system Boost
-- and md4c, which Zoidberg packages (the AUR bundles them).
-- Bundled, as the AUR does, because Zoidberg does not package them:
-- lunasvg, nativefiledialog-extended (with xdg-desktop-portal dialogs),
-- edlib, miniaudio and HashLibPlus, and YARA (the AUR links the system
-- one). ImHex's own libraries (libwolv, libromfs, the pattern language,
-- the disassembler library, Dear ImGui and its plot and node editors) are
-- part of ImHex.
-- Crypto: upstream needs mbedTLS 3, which Zoidberg does not package (Arch
-- Linux's mbedtls is 4.x); Fedora's backports of upstream's Nettle backend
-- and of upstream's AES-mode fix (patches/) build it on @core/nettle
-- instead (CRYPTO_BACKEND=nettle, as Fedora).
-- Left off: the .NET script loader, which needs the .NET SDK (only in
-- extra; the AUR lists it as optional too). Upstream's unit tests run in
-- test(), as Fedora's check() runs them (without the ones that need the
-- network).
--   main: imhex, libimhex, the plugins and the patterns
--   dev:  the .so link and the plugin SDK (/usr/share/imhex/sdk)

metadata({
	name = "imhex",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A Hex Editor for Reverse Engineers, Programmers and people that value their eye sight when working at 3 AM",
	website = "https://imhex.werwolv.net",
	git = "https://github.com/WerWolv/ImHex",
	-- ImHex is GPL-2.0-only; the pattern language is LGPL-2.1, and the
	-- bundled libraries are MIT (Dear ImGui, lunasvg, edlib, microtar,
	-- miniaudio), Zlib (nativefiledialog-extended), BSD-3-Clause (YARA)
	-- and Apache-2.0.
	license = "GPL-2.0-only AND LGPL-2.1-only AND MIT AND Zlib AND BSD-3-Clause AND Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "WerWolv and the ImHex contributors",
		website = "https://imhex.werwolv.net",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "imhex" },
		dev = {},
	},
	sub_provides = {
		main = { "libimhex.so", "imhex-patterns" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	ci = { tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" }, timeout = "5h" },
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "imhex" },
			hints = { dnf = "imhex", pacman = "imhex" },
		},
	},
	tags = { "hex-editor", "reverse-engineering", "binary", "imgui", "desktop" },
	sources = {
		{
			url = "https://github.com/WerWolv/ImHex/releases/download/v" .. version .. "/Full.Sources.tar.gz",
			name = "imhex-" .. version .. "-full-sources.tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/WerWolv/ImHex-Patterns/archive/refs/tags/ImHex-v" .. version .. ".tar.gz",
			name = "imhex-patterns-" .. version .. ".tar.gz",
			sha512 = patterns_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/dbus",
					"zoi:@core/file",
					"zoi:@core/fmt",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/libssh2",
					"zoi:@core/llvm",
					"zoi:@core/lz4",
					"zoi:@core/nettle",
					"zoi:@core/ninja",
					"zoi:@core/nlohmann-json",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/boost:dev",
					"zoi:@main/capstone",
					"zoi:@main/glfw:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/md4c:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/dbus",
					"zoi:@core/file",
					"zoi:@core/fmt",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libssh2",
					"zoi:@core/llvm:libs",
					"zoi:@core/lz4",
					"zoi:@core/nettle",
					"zoi:@core/openssl",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/boost",
					"zoi:@main/capstone",
					"zoi:@main/glfw",
					"zoi:@main/libglvnd",
					"zoi:@main/md4c",
					-- the file dialogs (nativefiledialog-extended's portal
					-- backend)
					"zoi:@main/xdg-desktop-portal",
				},
			},
			dev = {
				required = {
					"zoi:@main/imhex",
				},
			},
		},
	},
})

local src = "ImHex"
local patterns_src = "ImHex-Patterns-ImHex-v" .. version
-- The ImHex-Patterns directories installed, as the AUR installs them (the
-- build installs constants, encodings, includes, magic, nodes and patterns
-- itself).
local patterns_dirs = "constants encodings includes magic nodes patterns plugins scripts tests themes tips yara"
local dev_files = { "usr/lib/libimhex.so", "usr/share/imhex/sdk" }
-- The license texts: ImHex's and those of the bundled libraries.
local licenses = {
	{ "LICENSE" },
	{ "lib/third_party/imgui/imgui/LICENSE.txt", "imgui-LICENSE.txt" },
	{ "lib/third_party/microtar/LICENSE", "microtar-LICENSE" },
	{ "lib/third_party/miniaudio/LICENSE", "miniaudio-LICENSE" },
	{ "lib/third_party/xdgpp/LICENSE", "xdgpp-LICENSE" },
	{ "lib/third_party/lunasvg/LICENSE", "lunasvg-LICENSE" },
	{ "lib/third_party/nativefiledialog/LICENSE", "nativefiledialog-extended-LICENSE" },
	{ "lib/third_party/edlib/LICENSE", "edlib-LICENSE" },
	{ "lib/third_party/yara/yara/COPYING", "yara-COPYING" },
	{ "lib/external/pattern_language/LICENSE", "pattern_language-LICENSE" },
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in 0001-fix-aes-modes-in-data-processor.patch 0002-add-nettle-crypto-backend.patch; do
				patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p"
			done
			# The patterns where the offline build looks for them.
			rm -rf "$SRC/ImHex-Patterns"
			mv "$PATTERNS" "$SRC/ImHex-Patterns"
			# As Fedora: bundled copies of libraries used from the system
			# go, so the build cannot pick them up.
			rm -rf "$SRC/lib/third_party/capstone" "$SRC/lib/third_party/fmt" \
				"$SRC/lib/third_party/nlohmann_json"
		]],
			{ SRC = src, PATTERNS = patterns_src }
		)
	end)
end

function build()
	once.run("built", function()
		-- As the AUR (and Fedora): build type Release, which ImHex's build
		-- helpers expect, with fmt's deprecated heavy core for fmt 12. The
		-- build tree keeps its RPATH for the unit tests; installed files
		-- get none.
		sh.run(
			[[
			export CXXFLAGS="${CXXFLAGS:-} -DFMT_DEPRECATED_HEAVY_CORE"
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=Release ]] .. sh.words({
				"-Wno-dev",
				"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
				"-DCMAKE_SKIP_INSTALL_RPATH=ON",
				"-DIMHEX_OFFLINE_BUILD=ON",
				"-DIMHEX_IGNORE_BAD_CLONE=ON",
				"-DIMHEX_STRIP_RELEASE=OFF",
				"-DIMHEX_STRICT_WARNINGS=OFF",
				"-DIMHEX_BUNDLE_DOTNET=OFF",
				"-DIMHEX_ENABLE_UNIT_TESTS=ON",
				"-DIMHEX_VERSION=" .. version,
				"-DCRYPTO_BACKEND=nettle",
				"-DUSE_SYSTEM_BOOST=ON",
				"-DUSE_SYSTEM_CAPSTONE=ON",
				"-DUSE_SYSTEM_FMT=ON",
				"-DUSE_SYSTEM_LLVM=ON",
				"-DUSE_SYSTEM_MD4C=ON",
				"-DUSE_SYSTEM_NLOHMANN_JSON=ON",
			}),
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
		# As the AUR: no updater (Zoi updates ImHex), the rest of the
		# patterns, the icon and the README.
		rm -f "$ROOT/usr/bin/imhex-updater"
		install -dm755 "$ROOT/usr/share/imhex"
		for d in $DIRS; do
			cp -r --no-preserve=ownership "$SRC/ImHex-Patterns/$d" "$ROOT/usr/share/imhex/"
		done
		install -Dm644 "$SRC/resources/icon.svg" "$ROOT/usr/share/pixmaps/imhex.svg"
		# Upstream's metainfo under its old name, a symlink nothing needs.
		rm -f "$ROOT/usr/share/metainfo/net.werwolv.ImHex.appdata.xml"
	]],
		{ SRC = src, DIRS = patterns_dirs }
	)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	for _, l in ipairs(licenses) do
		zlicense(src .. "/" .. l[1], l[2])
	end
	zlicense(src .. "/ImHex-Patterns/LICENSE", "ImHex-Patterns-LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's unit tests, as Fedora runs them (without the ones
		-- that reach the network); then the staged program, its plugins,
		-- patterns and the libraries it links.
		main = [[
			cmake --build build --target unit_tests
			ctest --test-dir build --output-on-failure \
				--exclude-regex '(Helpers/StoreAPI|Helpers/TipsAPI|Helpers/ContentAPI)'
			test -x "$ROOT/usr/bin/imhex"
			test ! -e "$ROOT/usr/bin/imhex-updater"
			ls "$ROOT"/usr/lib/libimhex.so.* >/dev/null
			readelf -d "$ROOT"/usr/lib/libimhex.so.* | grep -q 'libnettle'
			readelf -d "$ROOT"/usr/lib/libimhex.so.* | grep -q 'libmagic'
			ls "$ROOT"/usr/lib/imhex/plugins/builtin.hexplug >/dev/null
			ls "$ROOT"/usr/lib/imhex/plugins/disassembler.hexplug >/dev/null
			readelf -d "$ROOT"/usr/lib/imhex/plugins/disassembler.hexplug | grep -q 'libcapstone'
			test -d "$ROOT/usr/share/imhex/patterns"
			test -d "$ROOT/usr/share/imhex/includes/std"
			test -d "$ROOT/usr/share/imhex/yara"
			test -f "$ROOT/usr/share/applications/imhex.desktop"
			test ! -e "$ROOT/usr/share/imhex/sdk"
		]],
		dev = [[
			test -L "$ROOT/usr/lib/libimhex.so"
			test -d "$ROOT/usr/share/imhex/sdk/cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
