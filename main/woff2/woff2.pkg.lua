local version = ZOI.VERSION or "1.0.3"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; matches Fedora's sources file
-- (SHA512). Upstream publishes no signature.
local sha512 =
	"c61447f633e521535b97a19826537ed23927c7709d74143c6fb39eb86c93635010883935f047da128389cb0b90e8e41780bacb695fc821cc67576b92c003e00f"

-- As Arch Linux builds it (shared libraries over the system's Brotli), with
-- its patch (patches/) that also installs the woff2_compress,
-- woff2_decompress and woff2_info tools. WebKitGTK and the GNOME font tools
-- read WOFF2 web fonts with it.

metadata({
	name = "woff2",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Web Open Font Format 2 reference implementation",
	website = "https://github.com/google/woff2",
	git = "https://github.com/google/woff2",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google",
		website = "https://github.com/google/woff2",
	},
	bins = { "woff2_compress", "woff2_decompress", "woff2_info" },
	provides = { "libwoff2common.so", "libwoff2dec.so", "libwoff2enc.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		-- Upstream uses the full version as the soname.
		libs = { "libwoff2common.so.1.0.3", "libwoff2dec.so.1.0.3", "libwoff2enc.so.1.0.3" },
		hints = { dnf = "woff2", pacman = "woff2" },
	},
	tags = { "c++", "library", "font", "web", "compression" },
	sources = {
		{
			url = "https://github.com/google/woff2/archive/v" .. version .. "/woff2-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/brotli",
					"zoi:@core/brotli:dev",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	test = {
		required = {
			-- the font the test round-trips
			"zoi:@main/fonts/ttf-dejavu",
		},
	},
	runtime = {
		required = {
			-- its .pc file requires brotli's
			"zoi:@core/brotli:dev",
			"zoi:@core/brotli:libs",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

local src = "woff2-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	cmake.configure(src, "build", { "-DCMAKE_POLICY_VERSION_MINIMUM=3.5" })
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream has no tests; the staged tools round-trip DejaVu Sans:
	-- compressed to WOFF2, inspected and decompressed again.
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		w="$(mktemp -d "$PWD/woff2-test.XXXXXX")"
		cp /usr/share/fonts/TTF/DejaVuSans.ttf "$w/f.ttf"
		"$ROOT/usr/bin/woff2_compress" "$w/f.ttf"
		head -c 4 "$w/f.woff2" | grep -q 'wOF2'
		"$ROOT/usr/bin/woff2_info" "$w/f.woff2" >/dev/null
		rm "$w/f.ttf"
		"$ROOT/usr/bin/woff2_decompress" "$w/f.woff2"
		test -s "$w/f.ttf"
		rm -rf "$w"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libwoff2dec libwoff2enc
	]])
	return true
end
