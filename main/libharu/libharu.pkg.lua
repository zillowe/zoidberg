local version = ZOI.VERSION or "2.4.6"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash is the one in Gentoo's
-- Manifest. Upstream signs nothing.
local sha512 =
	"c16b1770cd06ffb3d02649de2f4a9e84ca2c42d82183194e01802bf8c6745609a176185d00e37bb06cae9b3245c154cf7e267e47bd71b3b9aa572c28214fec69"

-- libHaru, a library that writes PDF files, as Arch Linux builds it. VTK
-- (@main/vtk) and Blender (@main/blender) export PDF with it.
--   main: the library
--   dev:  the headers and the .so link

metadata({
	name = "libharu",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for generating PDF files",
	website = "https://github.com/libharu/libharu",
	git = "https://github.com/libharu/libharu",
	license = "Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Takeshi Kanno, Antony Dovgal and the libHaru contributors",
		website = "https://github.com/libharu/libharu",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libhpdf.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				libs = { "libhpdf.so.2.4" },
				hints = { dnf = "libharu", pacman = "libharu", apt = "libhpdf-2.3.0" },
		},
	},
	tags = { "c", "library", "pdf" },
	sources = {
		{
			url = "https://github.com/libharu/libharu/archive/v" .. version .. "/libharu-" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/libpng",
					"zoi:@core/ninja",
					"zoi:@core/tar",
					"zoi:@core/zlib",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libpng",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/libharu",
				},
			},
		},
	},
})

local src = "libharu-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libhpdf.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_SHARED_LIBS=ON" })
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- Bindings for other languages, as examples.
	files.remove({ "usr/share/doc" })
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library writes a PDF file with one page.
		main = [[
			out="$(mktemp -d)"
			python3 -I - "$ROOT/usr/lib/libhpdf.so.2.4" "$out/page.pdf" <<'PY'
import ctypes, sys
hpdf = ctypes.CDLL(sys.argv[1])
hpdf.HPDF_New.restype = ctypes.c_void_p
hpdf.HPDF_AddPage.restype = ctypes.c_void_p
hpdf.HPDF_AddPage.argtypes = [ctypes.c_void_p]
hpdf.HPDF_SaveToFile.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
pdf = hpdf.HPDF_New(None, None)
assert pdf and hpdf.HPDF_AddPage(pdf)
assert hpdf.HPDF_SaveToFile(pdf, sys.argv[2].encode()) == 0
assert open(sys.argv[2], "rb").read(5) == b"%PDF-"
PY
			rm -r "$out"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/hpdf.h"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
