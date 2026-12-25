local version = ZOI.VERSION or "0.9.0"
local sh = REQUIRE("sh")
-- Repackaged upstream build (Zoidberg guidelines, 3.4): the package is two
-- JavaScript bundles (core.min.js and lib.min.js, bundled and minified with
-- esbuild from upstream's code and its npm dependencies meriyah and
-- astring) in a small Python module. Building them needs pnpm and the
-- npm dependency tree, which Zoidberg does not package, and yt-dlp
-- (@main/yt-dlp) refuses scripts whose SHA3-512 differs from the ones it
-- ships for this version, so a rebuild would also have to be
-- byte-identical. Move it to a source build (and to main) once Zoidberg
-- can build it that way.
--
-- Upstream's wheel from PyPI (also attached to the GitHub release); the
-- hash is the sha256 PyPI publishes for it, which matches the digest
-- GitHub publishes for the release asset. Upstream signs nothing.
local sha256 = "26645e3c6ef8cf9fe1ecd99fbbc56c4e2571ee00d0e405bf042b8ceeed55659b"
-- The SHA3-512 of the two bundles, as yt-dlp's
-- yt_dlp/extractor/youtube/jsc/_builtin/vendor/_info.py lists them for this
-- version (update them with the version).
local core_sha3 =
	"cd871f794977551e678f0a4ab4be2200210ebdc6a577778c66ffc93b890ed95ace74f4c861d308e8624fd53330bb658ef2a593b2c84a636bab2bfa945ceb9ac2"
local lib_sha3 =
	"598d95a352b2dbdd2717ae55345ecb3518a1477dcec6793146871981c499bafe2febc192374db02084c9be17b6f79be63d77ce5bf891ea05a621b7f4c8a7fbbb"

-- yt-dlp-ejs, yt-dlp's solver for YouTube's JavaScript challenges (the
-- "n" and signature functions): yt-dlp loads the bundles from this module
-- and runs them in a JavaScript runtime. yt-dlp uses Deno by default
-- (not packaged); Node.js (@core/nodejs, with --js-runtimes node) and Bun
-- (@extra/bun, --js-runtimes bun) work too. Installed as Arch Linux
-- installs it (python-installer, into site-packages).

metadata({
	name = "yt-dlp-ejs",
	repo = "extra",
	version = version,
	revision = "1",
	description = "External JavaScript for yt-dlp supporting many runtimes",
	website = "https://github.com/yt-dlp/ejs",
	git = "https://github.com/yt-dlp/ejs",
	-- The module is Unlicense; the bundles include meriyah (ISC) and
	-- astring (MIT).
	license = "Unlicense AND MIT AND ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Simon Sawicki and the yt-dlp contributors",
		website = "https://github.com/yt-dlp/ejs",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "pre-compiled" },
	compat = {
		hints = { dnf = "python3-yt-dlp-ejs", pacman = "yt-dlp-ejs", apt = "python3-yt-dlp-ejs" },
	},
	tags = { "python", "javascript", "youtube", "yt-dlp" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/py3/y/yt_dlp_ejs/yt_dlp_ejs-"
				.. version
				.. "-py3-none-any.whl",
			sha256 = sha256,
			extract = false,
		},
	},
})

dependencies({
	build = {
		types = {
			["pre-compiled"] = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/installer",
					"zoi:@core/unzip",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
		optional = {
			"zoi:@core/nodejs: a JavaScript runtime for the solver (yt-dlp --js-runtimes node)",
			"zoi:@extra/bun: a JavaScript runtime for the solver (yt-dlp --js-runtimes bun)",
		},
	},
})

local wheel = "yt_dlp_ejs-" .. version .. "-py3-none-any.whl"

function package()
	-- The wheel as upstream built it, installed into site-packages; the
	-- license from its metadata.
	sh.run(
		[[
		python -m installer --destdir="$ROOT" "$WHL"
		rm -rf wheel && mkdir wheel
		unzip -q -d wheel "$WHL" "yt_dlp_ejs-$VER.dist-info/*"
	]],
		{ WHL = wheel, VER = version }
	)
	zlicense("wheel/yt_dlp_ejs-" .. version .. ".dist-info/licenses/LICENSE")
end

function test()
	-- The staged module imports and returns the two bundles, and they are
	-- byte for byte the ones yt-dlp accepts.
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		ROOT="$ROOT" PYTHONPATH="$site" python3 - "$CORE" "$LIB" <<'EOF'
import hashlib
import importlib.resources
import os
import sys

import yt_dlp_ejs
from yt_dlp_ejs.yt import solver

assert yt_dlp_ejs.__file__.startswith(os.environ["ROOT"]), yt_dlp_ejs.__file__
assert solver.core() and solver.lib()
files = importlib.resources.files(solver)
for name, want in (("core.min.js", sys.argv[1]), ("lib.min.js", sys.argv[2])):
    got = hashlib.sha3_512((files / name).read_bytes()).hexdigest()
    assert got == want, f"{name}: {got}"
EOF
	]],
		{ CORE = core_sha3, LIB = lib_sha3 }
	)
	return true
end
