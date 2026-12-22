local version = ZOI.VERSION or "4.8"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream publishes no signature. The hash matches Arch Linux's sha512sums
-- for the release's sdist (attached to the GitHub release, as on PyPI).
local sha512 =
	"c7203429d633c2b2cef3af65cd7e9fb1c9caaaa7c49d5ca915bcd3fb6a177cdb516108c128e18f6d424e4bd5669bcef7503a066d4e6f86584c353d395e30e606"

-- As Arch Linux's python-argparse-manpage: manual pages generated from a
-- Python program's argparse parser (power-profiles-daemon's powerprofilesctl
-- page), a wheel built with setuptools. Upstream's tests install with pip
-- into a virtualenv (network); test() generates a page.

metadata({
	name = "argparse-manpage",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Build manual page from python's ArgumentParser object",
	website = "https://github.com/praiskup/argparse-manpage",
	git = "https://github.com/praiskup/argparse-manpage",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Gabriele Giammatteo and Pavel Raiskup",
		website = "https://github.com/praiskup",
	},
	bins = { "argparse-manpage" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "argparse-manpage" },
		hints = {
			dnf = "python3-argparse-manpage",
			pacman = "python-argparse-manpage",
			apt = "python3-argparse-manpage",
		},
	},
	tags = { "python", "cli", "documentation", "man" },
	sources = {
		{
			url = "https://github.com/praiskup/argparse-manpage/releases/download/v"
				.. version
				.. "/argparse_manpage-"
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
					"zoi:@core/python/packaging",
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

local src = "argparse_manpage-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- A manual page for a small argparse program.
	sh.run([=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		t="$(mktemp -d)"
		cat > "$t/probe.py" <<'PY'
import argparse


def get_parser():
    parser = argparse.ArgumentParser(prog="probe", description="A probe.")
    parser.add_argument("--zoi-flag", help="the flag")
    return parser
PY
		PYTHONPATH="$site" python3 "$ROOT/usr/bin/argparse-manpage" --pyfile "$t/probe.py" \
			--function get_parser --project-name probe --author zoi --output "$t/probe.1"
		grep -q "^\.TH" "$t/probe.1"
		grep -q "zoi" "$t/probe.1"
		rm -r "$t"
	]=])
	return true
end
