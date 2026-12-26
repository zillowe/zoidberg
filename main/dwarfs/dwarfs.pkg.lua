local version = ZOI.VERSION or "0.15.10"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release's source tarball, which carries the generated Thrift code and
-- manual pages; the hash matches the digest GitHub publishes for the file
-- and the AUR's dwarfs. Upstream does not sign it.
local sha256 = "036109bc210b5afa593a005f798918aacdd412a3d9dbf703bed2e70477454027"
-- The licenses of the parts that are built (REUSE.toml), in LICENSES/.
local licenses = { "Apache-2.0", "BSL-1.0", "GPL-3.0-or-later", "MIT" }

-- DwarFS, a compressed read-only file system for data with much redundancy,
-- built from source on the system libraries like the AUR's dwarfs: the
-- FUSE 3 driver, mkdwarfs, dwarfsck and dwarfsextract. Upstream's own
-- libraries are static and linked into the programs; nothing here builds on
-- them, so they and their headers are left out. AppManager
-- (@main/appmanager) opens AppImages in this format with it.
-- Upstream's tests take longer than the build; test() makes an image,
-- checks and extracts it.

metadata({
	name = "dwarfs",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fast high compression read-only file system",
	website = "https://github.com/mhx/dwarfs",
	git = "https://github.com/mhx/dwarfs",
	license = "GPL-3.0-or-later AND MIT AND Apache-2.0 AND BSL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Marcus Holland-Moritz",
		website = "https://github.com/mhx",
	},
	bins = { "dwarfs", "dwarfsck", "dwarfsextract", "mkdwarfs", "mount.dwarfs" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "dwarfs", "dwarfsextract", "mkdwarfs" },
	},
	tags = { "c++", "cli", "filesystem", "fuse", "compression" },
	sources = {
		{
			url = "https://github.com/mhx/dwarfs/releases/download/v" .. version .. "/dwarfs-" .. version .. ".tar.xz",
			sha256 = sha256,
		},
	},
	-- C++23 with many templates.
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/brotli:dev",
					"zoi:@core/cmake",
					"zoi:@core/flac:dev",
					"zoi:@core/fmt",
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/jemalloc",
					"zoi:@core/libarchive",
					"zoi:@core/lz4",
					"zoi:@core/ninja",
					"zoi:@core/nlohmann-json",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/xxhash",
					"zoi:@core/xz",
					"zoi:@core/zstd",
					"zoi:@main/boost:dev",
					"zoi:@main/chrono-date:dev",
					"zoi:@main/parallel-hashmap",
					"zoi:@main/range-v3",
					"zoi:@main/utfcpp",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/brotli:libs",
			"zoi:@core/flac:libs",
			"zoi:@core/fmt",
			"zoi:@core/fuse3",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/jemalloc",
			"zoi:@core/libarchive",
			"zoi:@core/lz4",
			"zoi:@core/openssl",
			"zoi:@core/xxhash",
			"zoi:@core/xz",
			"zoi:@core/zstd",
			"zoi:@main/boost",
		},
	},
})

local src = "dwarfs-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- Without assertions, as upstream's releases.
			"-DCMAKE_BUILD_TYPE=Release",
			"-DCMAKE_INSTALL_SBINDIR=bin",
			"-DDISABLE_CCACHE=ON",
			"-DDISABLE_MOLD=ON",
			-- A missing library stops the build instead of being downloaded.
			"-DFETCHCONTENT_FULLY_DISCONNECTED=ON",
			"-DWITH_TESTS=OFF",
			"-Wno-dev",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	files.remove({ "usr/include", "usr/lib" })
	-- Upstream's link is wrong when both directories are the same.
	sh.run([[ln -sfn dwarfs "$ROOT/usr/bin/mount.dwarfs"]])

	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test()
	-- An image behind a header, as in an AppImage, comes out as it went in.
	-- Mounting needs FUSE, which the build has not.
	sh.run([[
		bin="$ROOT/usr/bin"
		t="$(mktemp -d "$PWD/dwarfs-test.XXXXXX")"
		mkdir -p "$t/in/sub"
		head -c 300000 /dev/urandom > "$t/in/random"
		cp "$t/in/random" "$t/in/sub/copy"
		seq 20000 > "$t/in/sub/text"
		ln -s sub/text "$t/in/link"
		"$bin/mkdwarfs" -i "$t/in" -o "$t/image"
		"$bin/dwarfsck" --check-integrity -i "$t/image"
		{ head -c 4096 /dev/zero; cat "$t/image"; } > "$t/behind-header"
		mkdir "$t/out"
		"$bin/dwarfsextract" -O auto -i "$t/behind-header" -o "$t/out"
		diff -r --no-dereference "$t/in" "$t/out"
		rm -r "$t"

		readelf -d "$bin/dwarfs" | grep -q 'libfuse3'
		test "$(readlink "$bin/mount.dwarfs")" = dwarfs
		for l in libFLAC++ libbrotlienc liblz4 liblzma; do
			readelf -d "$bin/mkdwarfs" | grep -qF "$l"
		done
		ls "$ROOT"/usr/share/man/man1/dwarfsextract.1* >/dev/null
		test ! -e "$ROOT/usr/lib"
	]])
	return true
end
