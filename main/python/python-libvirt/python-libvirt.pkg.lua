local version = ZOI.VERSION or "12.10.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash is computed from the file whose
-- sha256 matches PyPI's. It is also checked against its signature, made with
-- the key @main/libvirt checks with.
local sha512 =
	"e8a1c2ed13ef5a775fc9017d51d94fae0c4baaba4045a299d0cad479ee15925aa617292f5ab8f03bf7828cdace1c62070e978f07c2dea2596c33a8221613b905"
local signing_keys = { "453B65310595562855471199CA68BE8010084C9C" }

-- The Python bindings of libvirt (the modules libvirt, libvirt_qemu,
-- libvirt_lxc and libvirtaio), as Arch Linux builds libvirt-python: a wheel,
-- with code generated from the API description of @main/libvirt, so update
-- both together. virt-manager and virt-install are written with it.
--
-- Not named libvirt: Zoi before 1.40 takes two packages of one name and
-- version for one, whatever their repositories, and this one needs the other
-- ("Cycle detected in dependency graph").

metadata({
	name = "python-libvirt",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python bindings for libvirt",
	website = "https://libvirt.org/python.html",
	git = "https://gitlab.com/libvirt/libvirt-python",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libvirt developers",
		website = "https://libvirt.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-libvirt", pacman = "libvirt-python", apt = "python3-libvirt" },
	},
	tags = { "python", "library", "virtualization" },
	sources = {
		{
			url = "https://download.libvirt.org/python/libvirt_python-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@main/libvirt:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@main/libvirt:libs",
		},
	},
	test = {
		required = {
			"zoi:@core/python/lxml",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "libvirt_python-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, which use libvirt's virtual driver, on the staged
	-- modules.
	python.test_import({ "libvirt", "libvirt_qemu", "libvirt_lxc", "libvirtaio" })
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC/tests"
		PYTHONPATH="$site" python3 -m pytest -q
	]],
		{ SRC = src }
	)
	return true
end
