local version = ZOI.VERSION or "0.9.6"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the 0.9.6 tag, as Arch Linux downloads it; the hash
-- is the one in Arch Linux's PKGBUILD (sha512sums). Upstream signs nothing.
local sha512 =
	"144db691c1cdfd4e52b838b8ed839b8d50d84d26a91a59b7460c3170f58a1c96b3ce4f51e6273835835291781215a87b8f2d2d87d1abf012e4c14b2cd4b3f4cf"

-- Filesystem event monitoring with inotify for Python (tuned-ppd watches
-- its configuration with it), as Arch Linux's python-pyinotify, with Arch's
-- Python 3.12 fix (patches/: asyncore is gone).

metadata({
	name = "pyinotify",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Monitoring filesystem events with inotify for Python",
	website = "https://github.com/seb-m/pyinotify",
	git = "https://github.com/seb-m/pyinotify",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sébastien Martini",
		website = "https://github.com/seb-m",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "inotify", "filesystem" },
	sources = {
		{
			url = "https://github.com/seb-m/pyinotify/archive/" .. version .. ".tar.gz",
			name = "python-pyinotify-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/patch",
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

local src = "pyinotify-" .. version

function prepare()
	once.run("patched", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/pyinotify-python-3.12-fix.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- An event on a watched directory, through the staged module.
	sh.run([=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		mkdir -p inotify-test
		PYTHONPATH="$site" python3 - <<'PY'
import os, pyinotify
wm = pyinotify.WatchManager()
seen = []
class H(pyinotify.ProcessEvent):
    def process_IN_CREATE(self, event):
        seen.append(event.name)
n = pyinotify.Notifier(wm, H(), timeout=2000)
wm.add_watch('inotify-test', pyinotify.IN_CREATE)
open('inotify-test/zoi', 'w').close()
if n.check_events():
    n.read_events()
    n.process_events()
assert seen == ['zoi'], seen
PY
	]=])
	return true
end
