local version = ZOI.VERSION or "4.70.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash matches Alpine Linux's APKBUILD (sha512). Arch
-- Linux builds the same tag from git. Upstream signs nothing.
local sha512 =
	"6274c757ba01c93331d6e67aa9f8c2002d2a5d3bb2759cee49b3226a6238ae46cfb5ec69c746f4f8e451d5dc61c242d85c230f9874f4abbabaf86e6980355e08"

-- tqdm, the progress bar library and `tqdm` command, built as Arch Linux's
-- python-tqdm, with its bash completion. The Vosk Python module
-- (@main/vosk-api:python) shows model downloads with it. Upstream's tests
-- need pytest-timeout (not packaged) and Arch Linux runs none; test()
-- drives the staged module and command.

metadata({
	name = "tqdm",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Fast, Extensible Progress Meter",
	website = "https://tqdm.github.io/",
	git = "https://github.com/tqdm/tqdm",
	license = "MPL-2.0 AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The tqdm developers",
		website = "https://github.com/tqdm/tqdm",
	},
	bins = { "tqdm" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		hints = { dnf = "python3-tqdm", pacman = "python-tqdm", apt = "python3-tqdm" },
	},
	tags = { "python", "library", "progress-bar", "cli" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/t/tqdm/tqdm-" .. version .. ".tar.gz",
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
		optional = {
			"zoi:@core/python/requests: the Telegram and Discord notifiers",
		},
	},
})

local src = "tqdm-" .. version

function build()
	sh.run(
		[[
		cd "$SRC"
		SETUPTOOLS_SCM_PRETEND_VERSION="$VER" python -m build --wheel --no-isolation
	]],
		{ SRC = src, VER = version }
	)
end

function package()
	python.install(src)
	-- As Arch Linux.
	sh.run(
		[[install -Dm644 "$SRC/tqdm/completion.sh" "$ROOT/usr/share/bash-completion/completions/tqdm"]],
		{ SRC = src }
	)
	zdoc(src .. "/README.rst")
	zlicense(src .. "/LICENCE")
end

function test()
	-- The version, a counted iteration, and the command passing lines
	-- through while counting them.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import io, sys
from importlib.metadata import version
import tqdm
assert version('tqdm') == sys.argv[1] == tqdm.__version__, tqdm.__version__
out = io.StringIO()
assert sum(tqdm.tqdm(range(100), file=out)) == 4950
assert '100/100' in out.getvalue(), out.getvalue()
PY
		test "$(seq 1 10 | PYTHONPATH="$site" python3 -P "$ROOT/usr/bin/tqdm" 2>/dev/null | wc -l)" = 10
		test -f "$ROOT/usr/share/bash-completion/completions/tqdm"
	]=],
		{ VER = version }
	)
	return true
end
