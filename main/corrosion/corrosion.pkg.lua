local version = ZOI.VERSION or "0.6.1"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Gentoo's Manifest
-- (SHA512). Arch Linux builds the same tag from git and upstream signs
-- nothing, so the hash pins it.
local sha512 =
	"2b0d1ccafd5472f2938d084995662c586f19cb5cd4ead20fa25e9516d595eb5f756cb2d9abb12dccfa944b52a1f8002c69a1a4d955409c9d194c6d885a6d48ca"

-- Corrosion, the CMake modules that build Rust crates with Cargo inside a
-- CMake project and link them into C and C++ targets (KDE's
-- cxx-rust-cssparser uses it), as Arch Linux builds it: the CMake package
-- only, without upstream's tests (-DCORROSION_BUILD_TESTS=OFF, as Arch
-- Linux), which build Rust and C++ sample projects. test() checks the
-- staged CMake package.

metadata({
	name = "corrosion",
	repo = "main",
	version = version,
	revision = "1",
	description = "Tool for integrating Rust into an existing CMake project",
	website = "https://corrosion-rs.github.io/corrosion/",
	git = "https://github.com/corrosion-rs/corrosion",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Corrosion contributors",
		website = "https://github.com/corrosion-rs/corrosion",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "usr/lib/cmake/Corrosion/CorrosionConfig.cmake" },
		hints = { dnf = "corrosion", pacman = "corrosion" },
	},
	tags = { "cmake", "rust", "build-tool" },
	sources = {
		{
			url = "https://github.com/corrosion-rs/corrosion/archive/v" .. version .. ".tar.gz",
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
					-- configure looks for rustc and cargo
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/cmake",
			"zoi:@core/rust",
		},
	},
})

local src = "corrosion-" .. version

function build()
	cmake.configure(src, "build", {
		"-DCMAKE_INSTALL_LIBEXECDIR=lib",
		"-DCORROSION_BUILD_TESTS=OFF",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	sh.run(
		[[
		d="$ROOT/usr/lib/cmake/Corrosion"
		test -f "$d/CorrosionConfig.cmake"
		grep -q "$VER" "$d/CorrosionConfigVersion.cmake"
		test -f "$ROOT/usr/share/cmake/Corrosion.cmake"
		test -f "$ROOT/usr/share/cmake/FindRust.cmake"
	]],
		{ VER = version }
	)
	return true
end
