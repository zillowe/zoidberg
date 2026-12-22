local version = ZOI.VERSION or "25.4.16"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"13280875ec0bc7d8e7296cf4f5a8aee687521dde5ec59e370f05fc648a6c344e1d8c956bf63136b4181ae0863285ccf7e5a06edb17d2272ec089783dba9656b5"
-- GitHub's archive of the v25.4.16 tag; the hash matches Arch Linux's
-- PKGBUILD (sha512). Upstream signs nothing.

-- As Arch Linux's python-automat (Twisted's state machines): a wheel built
-- from the tagged tree (setuptools-scm, told the version, as the archive
-- has no git metadata) and installed with installer. automat-visualize
-- needs the graphviz Python module (optional in Arch Linux, not packaged).
--
-- Arch Linux's check() needs Twisted, graphviz and pytest-benchmark;
-- Twisted depends on this package, so test() runs a state machine with the
-- staged module instead.

metadata({
	name = "automat",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Self-service finite-state machines for the programmer on the go",
	website = "https://automat.readthedocs.io/",
	git = "https://github.com/glyph/automat",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Glyph Lefkowitz",
		website = "https://github.com/glyph",
	},
	bins = { "automat-visualize" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-automat", pacman = "python-automat", apt = "python3-automat" },
	},
	tags = { "python", "library", "state-machine" },
	sources = {
		{
			url = "https://github.com/glyph/automat/archive/v" .. version .. ".tar.gz",
			name = "automat-" .. version .. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/setuptools-scm",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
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

local src = "automat-" .. version

function build()
	sh.run(
		[[
		export SETUPTOOLS_SCM_PRETEND_VERSION="$VER"
		cd "$SRC" && python -m build --wheel --no-isolation
	]],
		{ SRC = src, VER = version }
	)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
from automat import MethodicalMachine
class Light:
    _machine = MethodicalMachine()
    @_machine.state(initial=True)
    def off(self):
        pass
    @_machine.state()
    def on(self):
        pass
    @_machine.input()
    def flip(self):
        pass
    @_machine.output()
    def _lit(self):
        return 'lit'
    off.upon(flip, enter=on, outputs=[_lit])
    on.upon(flip, enter=off, outputs=[])
light = Light()
assert light.flip() == ['lit'] and light.flip() == []
assert version('automat') == VER, version('automat')]==]

function test()
	-- A state machine runs with the staged module, at the packaged version.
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
