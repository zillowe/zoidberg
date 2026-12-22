local version = ZOI.VERSION or "0.7.5"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- kernel.org's cgit snapshot of the v0.7.5 tag, as Arch Linux downloads it;
-- the hash is the one in Arch Linux's PKGBUILD (sha512sums). Upstream signs
-- nothing for snapshots.
local sha512 =
	"6ecf3791bdd0dbe94b9dc4f6f3714294e28b0bb598f37b81f6b7c164a4a66c1bc4c1b305e332ff73778d1cbe20a2e7a3037b082dee9e374f739c7c22eaa82370"

-- Linux /proc abstraction classes for Python (tuned's scheduler and IRQ
-- plug-ins), as Arch Linux's python-linux-procfs, with the pflags tool.

metadata({
	name = "linux-procfs",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Linux /proc abstraction classes for Python",
	website = "https://git.kernel.org/pub/scm/libs/python/python-linux-procfs/python-linux-procfs.git",
	git = "https://git.kernel.org/pub/scm/libs/python/python-linux-procfs/python-linux-procfs.git",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Arnaldo Carvalho de Melo, John Kacur and the python-linux-procfs contributors",
		website = "https://git.kernel.org/pub/scm/libs/python/python-linux-procfs/python-linux-procfs.git",
	},
	bins = { "pflags" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "proc", "linux" },
	sources = {
		{
			url = "https://git.kernel.org/pub/scm/libs/python/python-linux-procfs/python-linux-procfs.git/snapshot/python-linux-procfs-"
				.. version
				.. ".tar.gz",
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

local src = "python-linux-procfs-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test (as Arch Linux runs it), then this process's own
	-- /proc entry through the staged module.
	sh.run([[cd "$SRC" && python bitmasklist_test.py]], { SRC = src })
	sh.run([[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c 'import os, procfs; p = procfs.process(os.getpid()); assert p["stat"]["pid"] == os.getpid()'
	]])
	return true
end
