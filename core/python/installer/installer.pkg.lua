local version = ZOI.VERSION or "1.1.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "0dab0a9d01c1bf7e001b1a41b8380a56ec6df22db6916e919bcb3063adfe3fdbbabae7fc4000915b93c704d5251d976beecdf2cc026eb9d18b6e798d9bbe0979"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "installer",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A library for installing Python wheels",
	website = "https://github.com/pypa/installer",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The installer developers",
		website = "https://github.com/pypa/installer",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/i/installer/installer-" .. version .. ".tar.gz",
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

local src = "installer-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and a small wheel (made here) installed into a
	-- scheme of its own, its module and RECORD in place.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('installer') == sys.argv[1], version('installer')
import base64, hashlib, os, tempfile, zipfile
from installer import install
from installer.destinations import SchemeDictionaryDestination
from installer.sources import WheelFile
d = tempfile.mkdtemp()
whl = os.path.join(d, "zoitest-1.0-py3-none-any.whl")
body = b"VALUE = 42\n"
digest = base64.urlsafe_b64encode(hashlib.sha256(body).digest()).rstrip(b"=").decode()
with zipfile.ZipFile(whl, "w") as z:
    z.writestr("zoitest.py", body)
    z.writestr("zoitest-1.0.dist-info/METADATA", "Metadata-Version: 2.1\nName: zoitest\nVersion: 1.0\n")
    z.writestr("zoitest-1.0.dist-info/WHEEL", "Wheel-Version: 1.0\nGenerator: zoi\nRoot-Is-Purelib: true\nTag: py3-none-any\n")
    z.writestr("zoitest-1.0.dist-info/RECORD", f"zoitest.py,sha256={digest},{len(body)}\nzoitest-1.0.dist-info/RECORD,,\n")
scheme = {k: os.path.join(d, k) for k in ("purelib", "platlib", "headers", "scripts", "data")}
dest = SchemeDictionaryDestination(scheme, interpreter=sys.executable, script_kind="posix")
with WheelFile.open(whl) as source:
    install(source, dest, {})
assert open(os.path.join(d, "purelib", "zoitest.py"), "rb").read() == body
assert os.path.isfile(os.path.join(d, "purelib", "zoitest-1.0.dist-info", "RECORD"))
PY
	]=],
		{ VER = version }
	)
	return true
end
