local version = ZOI.VERSION or "0.33"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "9bd46b2f302599d3c86bd0f221bc3f527f8e5964dc35679e6f1af0106654d073bdaf099fbfa4189288166a06114cff05305a031fbb9ac71c94e81d7b1231c2e3"
-- Upstream does not sign releases. The hash matches Gentoo's Manifest
-- for the same GitHub archive.

metadata({
	name = "pyelftools",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Library for analyzing ELF files and DWARF debugging information",
	website = "https://github.com/eliben/pyelftools",
	license = "Unlicense",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pyelftools developers",
		website = "https://github.com/eliben/pyelftools",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "readelf.py" },
		hints = { pacman = "python-pyelftools" },
	},
	tags = { "python", "library", "elf", "dwarf" },
	sources = {
		{
			url = "https://github.com/eliben/pyelftools/archive/v" .. version .. ".tar.gz",
			name = "pyelftools-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "pyelftools-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and the Python interpreter's own ELF file read:
	-- its header, sections and dynamic segment.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pyelftools') == sys.argv[1], version('pyelftools')
import os
from elftools.elf.elffile import ELFFile
with open(os.path.realpath(sys.executable), "rb") as f:
    elf = ELFFile(f)
    assert elf.header["e_machine"] == "EM_X86_64"
    assert elf.get_section_by_name(".text") is not None
    assert any(s.name == ".dynamic" for s in elf.iter_sections())
PY
	]=],
		{ VER = version }
	)
	return true
end
