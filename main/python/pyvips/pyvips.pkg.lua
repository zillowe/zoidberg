local version = ZOI.VERSION or "3.2.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"5fa47cdce4e7f450747c118c12fde913e0710850c6015d8ec4f5af490003a347"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes for
-- the sdist. (Arch Linux is at 3.1.1.)

-- As Arch Linux's python-pyvips (libvips' Python binding; libvips' own test
-- suite runs through it): built in CFFI API mode against libvips (found
-- with pkgconfig) with setuptools and installed with installer. NumPy stays
-- optional, as upstream lists it (Arch Linux makes it required).
--
-- Upstream's tests need image files the sdist does not ship; test() builds
-- and measures images with the staged binding.

metadata({
	name = "pyvips",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Binding for the libvips image processing library",
	website = "https://github.com/libvips/pyvips",
	git = "https://github.com/libvips/pyvips",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "John Cupitt",
		website = "https://github.com/jcupitt",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pyvips", pacman = "python-pyvips", apt = "python3-pyvips" },
	},
	tags = { "python", "library", "image", "bindings" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pyvips/pyvips-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/gzip",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cffi",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
					"zoi:@main/libvips",
					"zoi:@main/libvips:dev",
					"zoi:@main/python/pkgconfig",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@core/python/cffi",
			"zoi:@main/libvips",
			"zoi:@main/python/pkgconfig",
		},
	},
})

local src = "pyvips-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

local check = [==[
from importlib.metadata import version
import pyvips
assert pyvips.API_mode, 'built in ABI mode'
im = pyvips.Image.black(16, 8) + 128
assert (im.width, im.height, im.avg()) == (16, 8, 128)
png = im.cast('uchar').pngsave_buffer()
assert pyvips.Image.new_from_buffer(png, '').avg() == 128
assert version('pyvips') == VER, version('pyvips')]==]

function test()
	-- The staged binding, in API mode, builds an image, round-trips it through
	-- PNG and measures it.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
