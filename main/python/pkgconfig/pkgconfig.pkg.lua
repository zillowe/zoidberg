local version = ZOI.VERSION or "1.6.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "4a5a6631ce937fafac457104a40d558785a658bbdca5c49b6295bc3fd651907f"

-- As Arch Linux's python-pkgconfig: a Python interface to pkg-config
-- (hotdoc's C and GI extensions), a wheel built with poetry-core.
-- test() queries a .pc file written for it.

metadata({
	name = "pkgconfig",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Interface Python with pkg-config",
	website = "https://github.com/matze/pkgconfig",
	git = "https://github.com/matze/pkgconfig",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Matthias Vogelgesang",
		website = "https://github.com/matze",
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
			dnf = "python3-pkgconfig",
			pacman = "python-pkgconfig",
			apt = "python3-pkgconfig",
		},
	},
	tags = { "python", "library", "pkg-config", "build" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pkgconfig/pkgconfig-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/python/poetry-core",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/pkgconf",
			"zoi:@core/python",
		},
	},
})

local src = "pkgconfig-" .. version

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
		printf 'Name: zoiprobe\nDescription: probe\nVersion: 1.2\nCflags: -I/zoi\nLibs: -lzoi\n' > "$t/zoiprobe.pc"
		PKG_CONFIG_PATH="$t" PYTHONPATH="$site" python3 - <<'PY'
import pkgconfig
assert pkgconfig.exists("zoiprobe")
assert pkgconfig.modversion("zoiprobe") == "1.2"
assert pkgconfig.libs("zoiprobe") == "-lzoi"
PY
		rm -r "$t"
	]=])
	return true
end
