local version = ZOI.VERSION or "4.16.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "a46564258597913027f8104ab84dc15cb09434f978e3cac423d2e7c916b400d24627351cd0cc7095e21b01246a6c7b0bcfc062e7c9c5e56e9b71fb4d659560bd"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "typing-extensions",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Backported and Experimental Type Hints for Python 3.9+",
	website = "https://github.com/python/typing_extensions",
	license = "PSF-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The typing_extensions developers",
		website = "https://github.com/python/typing_extensions",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "typing" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/t/typing_extensions/typing_extensions-" .. version .. ".tar.gz",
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

local src = "typing_extensions-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and a runtime-checkable Protocol and a TypedDict.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('typing-extensions') == sys.argv[1], version('typing-extensions')
from typing_extensions import Protocol, TypedDict, get_type_hints, runtime_checkable
@runtime_checkable
class Named(Protocol):
    name: str
class Pkg:
    name = "zoi"
class Meta(TypedDict):
    name: str
    version: int
assert isinstance(Pkg(), Named)
assert get_type_hints(Meta) == {"name": str, "version": int}
PY
	]=],
		{ VER = version }
	)
	return true
end
