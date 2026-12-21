local version = ZOI.VERSION or "26.3.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "1e87b250567ed978b6c44de4908c8ad2e7672bd9c3dc3ecaf98f222b44631e8dc3c88c4546d49cbfee9b368cedd7bd2eae3098a7c523f0f8ab4b164085098b71"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 (Gentoo and Arch Linux build the GitHub tarball instead).

-- Zoidberg's Python is built without ensurepip, so this is where pip comes
-- from. Its dependencies stay vendored (src/pip/_vendor), as upstream ships
-- them and Arch Linux keeps them.
metadata({
	name = "pip",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "The PyPA recommended tool for installing Python packages",
	website = "https://pip.pypa.io/",
	-- pip is MIT; the vendored libraries keep their own licenses (MIT,
	-- BSD, Apache-2.0, MPL-2.0 for certifi), shipped in its dist-info.
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pip developers",
		website = "https://github.com/pypa/pip",
	},
	bins = { "pip", "pip3" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pip3" },
		hints = { dnf = "python3-pip", pacman = "python-pip" },
	},
	tags = { "python", "cli", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pip/pip-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/flit-core",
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

local src = "pip-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

-- A smoke test of the staged pip (its test suite needs network access and
-- many test-only modules), run the way QEMU's configure uses it.
function test()
	-- The packaged version, its commands, and a small wheel (made here)
	-- installed offline into a target directory.
	sh.run(
		[=[
		test -x "$ROOT/usr/bin/pip"
		test -x "$ROOT/usr/bin/pip3"
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pip') == sys.argv[1], version('pip')
import base64, hashlib, os, subprocess, tempfile, zipfile
out = subprocess.run([sys.executable, "-m", "pip", "--version"], capture_output=True, text=True, check=True).stdout
assert out.startswith("pip " + sys.argv[1] + " "), out
d = tempfile.mkdtemp()
whl = os.path.join(d, "zoitest-1.0-py3-none-any.whl")
body = b"VALUE = 42\n"
digest = base64.urlsafe_b64encode(hashlib.sha256(body).digest()).rstrip(b"=").decode()
with zipfile.ZipFile(whl, "w") as z:
    z.writestr("zoitest.py", body)
    z.writestr("zoitest-1.0.dist-info/METADATA", "Metadata-Version: 2.1\nName: zoitest\nVersion: 1.0\n")
    z.writestr("zoitest-1.0.dist-info/WHEEL", "Wheel-Version: 1.0\nGenerator: zoi\nRoot-Is-Purelib: true\nTag: py3-none-any\n")
    z.writestr("zoitest-1.0.dist-info/RECORD", f"zoitest.py,sha256={digest},{len(body)}\nzoitest-1.0.dist-info/RECORD,,\n")
subprocess.run([sys.executable, "-m", "pip", "install", "--disable-pip-version-check", "--no-index",
    "--no-deps", "--target", os.path.join(d, "t"), whl], check=True)
assert os.path.isfile(os.path.join(d, "t", "zoitest.py"))
PY
	]=],
		{ VER = version }
	)
	return true
end
