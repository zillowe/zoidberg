local version = ZOI.VERSION or "15.0.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "edd07a4824c6b40189fb7ac9bc4c52536e9780fbbfbddf6f1e2502c31b068c36"

-- As Arch Linux's python-rich: rich text and formatting in the terminal (tables,
-- progress bars, Markdown, syntax highlighting), a wheel built with
-- poetry-core. sphinx-theme-builder and diagnostic print with it.
-- Upstream's tests need pytest plugins not packaged; test() renders a table.

metadata({
	name = "rich",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Render rich text, tables, progress bars, syntax highlighting, markdown and more to the terminal",
	website = "https://github.com/Textualize/rich",
	git = "https://github.com/Textualize/rich",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Will McGugan",
		website = "https://github.com/willmcgugan",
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
			dnf = "python3-rich",
			pacman = "python-rich",
			apt = "python3-rich",
		},
	},
	tags = { "python", "library", "terminal", "cli" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/r/rich/rich-"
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
			"zoi:@core/python",
			"zoi:@core/python/markdown-it-py",
			"zoi:@core/python/pygments",
		},
	},
})

local src = "rich-" .. version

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
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('rich') == sys.argv[1], version('rich')
from rich.console import Console
from rich.table import Table
console = Console(record=True, width=40, color_system=None)
table = Table("name", "value")
table.add_row("zoi", "rich")
console.print(table)
console.print("[bold]bold[/bold] text")
out = console.export_text()
assert "zoi" in out and "bold text" in out, out
PY
	]=],
		{ VER = version }
	)
	return true
end
