local version = ZOI.VERSION or "1.4.6"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitLab's archive of the v1.4.6 tag; the hash matches Arch Linux's
-- PKGBUILD (sha256, the only one it publishes). Upstream signs nothing.
local sha256 = "34a98fd7c5dbd76232a9e2efeda61e3b6d3c00a76ab084192fa1601e0b7d8bc5"

-- As Arch Linux's python-sphinx-lv2-theme: the minimal static Sphinx
-- theme of the LV2 project's documentation (lilv, sratom and the other LV2
-- libraries use it), a wheel built with setuptools and installed with
-- installer, with upstream's NEWS and README. Upstream has no tests.

metadata({
	name = "sphinx-lv2-theme",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Minimal static Sphinx theme of the LV2 documentation",
	website = "https://gitlab.com/lv2/sphinx_lv2_theme",
	git = "https://gitlab.com/lv2/sphinx_lv2_theme",
	license = "0BSD",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Robillard",
		website = "https://drobilla.net/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "python-sphinx-lv2-theme", apt = "python3-sphinx-lv2-theme" },
	},
	tags = { "python", "documentation", "sphinx", "theme" },
	sources = {
		{
			url = "https://gitlab.com/lv2/sphinx_lv2_theme/-/archive/v"
				.. version
				.. "/sphinx_lv2_theme-v"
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
					"zoi:@core/gzip",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/sphinx",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/sphinx",
		},
	},
})

local src = "sphinx_lv2_theme-v" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	sh.run([[install -Dm644 "$SRC/NEWS" "$SRC/README.md" -t "$ROOT/usr/share/doc/sphinx-lv2-theme/"]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- A one-page Sphinx project built with the staged theme.
	sh.run([=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		t="$(mktemp -d)"
		printf 'project = "zoi"\nhtml_theme = "sphinx_lv2_theme"\n' > "$t/conf.py"
		printf 'Probe\n=====\n\nHello.\n' > "$t/index.rst"
		PYTHONPATH="$site" python3 -m sphinx -q -b html "$t" "$t/html"
		grep -q Hello "$t/html/index.html"
		ls "$t"/html/_static/*.css >/dev/null
		rm -r "$t"
	]=])
	return true
end
