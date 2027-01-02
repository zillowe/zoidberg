local version = ZOI.VERSION or "3.10.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v3.9.1 tag, pinned by the hash in Fedora's
-- frei0r-plugins sources (sha512; Homebrew's sha256 of the same archive
-- matches). Arch Linux builds the signed git tag; the archive carries no
-- signature.
local sha512 =
	"5952f9d8156056e57f238c56e8e5f2ccd727cb3daf5695528e79330976fb0afbfccf9d9b179c72cf622a2affc22d664fb0d135707e829a72ff9f85a50de184bd"

-- As Arch Linux (CMake, the plugins in /usr/lib/frei0r-1), with upstream's
-- contract tests: the Cairo plugins (cairoimagegrid, cairogradient, mirr0r,
-- shake0scillate, cairoaffineblend and cairoblend, with @main/cairo), the
-- gavl plugins scale0tilt and vectorscope (with @main/gavl) and the
-- OpenGL/EGL shader filter shadert0y (with @main/libglvnd) are built.
-- Off, because Zoidberg lacks the library (Arch Linux builds them):
--   OpenCV:        facebl0r and facedetect (OpenCV is not packaged)
-- core/ffmpeg's frei0r filter loads these plugins (--enable-frei0r).
-- Neither cairo, gavl nor libglvnd depends on ffmpeg or this package, so
-- there is no build cycle.

metadata({
	name = "frei0r-plugins",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Collection of video effect plugins",
	website = "https://frei0r.dyne.org/",
	git = "https://github.com/dyne/frei0r",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dyne.org and the frei0r contributors",
		website = "https://frei0r.dyne.org/",
	},
	-- main: the plugins (/usr/lib/frei0r-1)
	-- dev: frei0r.h, frei0r.hpp and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "c++", "plugin", "video", "effects" },
	sources = {
		{
			url = "https://github.com/dyne/frei0r/archive/v" .. version .. "/frei0r-plugins-" .. version .. ".tar.gz",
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
					"zoi:@core/pkgconf",
					"zoi:@main/cairo:dev",
					"zoi:@main/gavl:dev",
					-- libGL, libEGL and their headers (shadert0y)
					"zoi:@main/libglvnd",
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
					"zoi:@main/cairo",
					"zoi:@main/gavl",
					"zoi:@main/libglvnd",
				},
			},
			dev = {},
		},
	},
})

local src = "frei0r-" .. version
local build_dir = "build"

function build()
	once.run("built", function()
		-- pixs0r aborts (libstdc++'s assertions) when its minimum block
		-- height is set above its maximum: order the two.
		sh.run(
			[[
			f="$SRC/src/filter/pixs0r/pixs0r.cc"
			sed -i 's/param_type(min_bh, max_bh)/param_type(std::min(min_bh, max_bh), std::max(min_bh, max_bh))/' "$f"
			grep -q 'std::max(min_bh, max_bh)' "$f"
		]],
			{ SRC = src }
		)
		cmake.configure(src, build_dir, {
			"-DWITHOUT_OPENCV=ON",
			"-DWITHOUT_CAIRO=OFF",
			"-DWITHOUT_GAVL=OFF",
			"-DWITHOUT_OPENGL=OFF",
		})
		cmake.build(build_dir)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	cmake.install(build_dir)
	if sub == "main" then
		files.keep({ "usr/lib/frei0r-1" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's contract tests (each plugin's API and pixel output),
		-- then the installed plugins export the frei0r entry points.
		main = [[
			n=0
			for p in "$ROOT"/usr/lib/frei0r-1/*.so; do
				readelf -Ws --dyn-syms "$p" | grep -q ' f0r_construct$' \
					|| { echo "not a frei0r plugin: $p" >&2; exit 1; }
				n=$((n + 1))
			done
			test "$n" -gt 80
			for p in brightness distort0r lenscorrection addition xfade0r; do
				test -f "$ROOT/usr/lib/frei0r-1/$p.so"
			done
			# The Cairo plugins and the OpenGL/EGL shader filter.
			for p in cairoimagegrid cairogradient mirr0r shake0scillate cairoaffineblend cairoblend; do
				readelf -d "$ROOT/usr/lib/frei0r-1/$p.so" | grep -q 'NEEDED.*\[libcairo\.so' \
					|| { echo "not built with Cairo: $p" >&2; exit 1; }
			done
			readelf -d "$ROOT/usr/lib/frei0r-1/shadert0y.so" | grep -q 'NEEDED.*\[libEGL\.so'
			# The gavl plugins.
			for p in scale0tilt vectorscope; do
				readelf -d "$ROOT/usr/lib/frei0r-1/$p.so" | grep -q 'NEEDED.*\[libgavl\.so' \
					|| { echo "not built with gavl: $p" >&2; exit 1; }
			done
		]],
		dev = [[
			test -f "$ROOT/usr/include/frei0r.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" frei0r
		]],
	}
	if sub == "main" then
		-- Left out, all about the single-library bundle, which is not built
		-- here: two configure it with OpenCV, and one takes a libstdc++
		-- template GCC 16 exports for a leaked symbol.
		cmake.test(build_dir, {
			"-E",
			"^(bundle-profile-all|bundle-profile-explicit|bundle-symbol-probe-exports)$",
		})
	end
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
