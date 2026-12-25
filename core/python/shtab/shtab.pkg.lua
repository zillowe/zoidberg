local version = ZOI.VERSION or "1.14.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "337d714de53d3168e788266d8df3305e811fe4da4072e8a18ac1ae58b97190b0309b8fa32163b456702c8215d8a6381cddde2ab9f92f06b1f7ccbccd5c957109"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "shtab",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Automagic shell tab completion for Python CLI applications",
	website = "https://github.com/iterative/shtab",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The shtab developers",
		website = "https://github.com/iterative/shtab",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "shtab" },
		hints = { dnf = "python3-shtab", pacman = "python-shtab" },
	},
	tags = { "python", "library", "completion" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/shtab/shtab-" .. version .. ".tar.gz",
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
					"zoi:@core/python/setuptools-scm",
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

local src = "shtab-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	-- As Arch Linux: shtab's own completions.
	sh.run([[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		install -d "$ROOT/usr/share/bash-completion/completions" "$ROOT/usr/share/zsh/site-functions"
		PYTHONPATH="$site" python -m shtab --print-own-completion bash > "$ROOT/usr/share/bash-completion/completions/shtab"
		PYTHONPATH="$site" python -m shtab --print-own-completion zsh > "$ROOT/usr/share/zsh/site-functions/_shtab"
	]])
	zlicense(src .. "/LICENCE")
end

function test()
	-- The packaged version, its own completions installed, and a completion
	-- script generated for an argparse parser.
	sh.run(
		[=[
		test -s "$ROOT/usr/share/bash-completion/completions/shtab"
		test -s "$ROOT/usr/share/zsh/site-functions/_shtab"
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('shtab') == sys.argv[1], version('shtab')
import argparse
import shtab
p = argparse.ArgumentParser(prog="zoitool")
p.add_argument("--verbose", action="store_true")
p.add_argument("file")
out = shtab.complete(p, shell="bash")
assert "zoitool" in out and "--verbose" in out
PY
	]=],
		{ VER = version }
	)
	return true
end
