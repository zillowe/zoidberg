local version = ZOI.VERSION or "1.7.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API), the one Arch Linux's PKGBUILD pins.
local sha256 = "e18e5a84bca4ea18c1b9e8384958e2f6d296195c901a448f71f830b22b89c225"

-- As Arch Linux's python-aaf2: pyaaf2, a pure Python module that reads and
-- writes Advanced Authoring Format (AAF) files, the interchange format of
-- Avid and other editors (OpenTimelineIO's AAF adapter uses it), a wheel
-- built with setuptools. test() writes an AAF file and reads it back.

metadata({
	name = "aaf2",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Read and write Advanced Authoring Format (AAF) files",
	website = "https://pyaaf.readthedocs.io/",
	git = "https://github.com/markreidvfx/pyaaf2",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mark Reid",
		website = "https://github.com/markreidvfx",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = {
			dnf = "python3-pyaaf2",
			pacman = "python-aaf2",
			apt = "python3-aaf2",
		},
	},
	tags = { "python", "library", "video", "aaf" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pyaaf2/pyaaf2-" .. version .. ".tar.gz",
			sha256 = sha256,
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

local src = "pyaaf2-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		t="$(mktemp -d)"
		PYTHONPATH="$site" python3 - "$t/probe.aaf" "$VER" <<'PY'
import sys
import aaf2
assert aaf2.__version__ == sys.argv[2], aaf2.__version__
with aaf2.open(sys.argv[1], "w") as f:
    mob = f.create.CompositionMob()
    mob.name = "probe"
    f.content.mobs.append(mob)
with aaf2.open(sys.argv[1], "r") as f:
    assert [m.name for m in f.content.compositionmobs()] == ["probe"]
PY
		rm -r "$t"
	]=],
		{ VER = version }
	)
	return true
end
