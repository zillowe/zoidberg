local version = ZOI.VERSION or "1.9.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.9.0 tag, as Arch Linux downloads it; the hash
-- matches Arch Linux's PKGBUILD and Fedora's sources file (sha512).
-- Upstream signs nothing.
local sha512 =
	"9ed033e9fb0a5a531a93d85d8d3c0afb67ec009b851146c76f819617cc13b28a6e6dc412899690baec2aa57d57389a347968c649eb99fefa6f782340166f83c4"

-- The Linux distribution information module (os-release), as Arch Linux's
-- python-distro, with its distro command. hplip's tools identify the
-- system with it.

metadata({
	name = "distro",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Linux OS platform information API",
	website = "https://github.com/python-distro/distro",
	git = "https://github.com/python-distro/distro",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Nir Cohen and the distro contributors",
		website = "https://github.com/python-distro/distro",
	},
	bins = { "distro" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "cli" },
	sources = {
		{
			url = "https://github.com/python-distro/distro/archive/v" .. version .. ".tar.gz",
			name = "python-distro-" .. version .. ".tar.gz",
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

local src = "distro-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	sh.run(
		[[install -Dm644 "$SRC/README.md" "$SRC/CHANGELOG.md" -t "$ROOT/usr/share/doc/python-distro"]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and the module reading an os-release file.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		printf 'ID=parlex\nNAME="Parlex Linux"\nVERSION_ID=1\n' > os-release-test
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('distro') == sys.argv[1], version('distro')
import distro
d = distro.LinuxDistribution(include_lsb=False, include_uname=False, os_release_file='os-release-test')
assert d.id() == 'parlex', d.id()
PY
	]=],
		{ VER = version }
	)
	return true
end
