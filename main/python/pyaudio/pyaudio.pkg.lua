local version = ZOI.VERSION or "0.2.14"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI's sdist, as Arch Linux builds it; the hash matches Gentoo's
-- Manifest (sha512). PyPI sdists are not PGP-signed.
local sha512 =
	"2133db0968edcb0d82c6c1922f842d045a32c77998cfae8b38a041c67650cfacf9f6354c8a252db1b5148f73d229940b4c27064b400d2de7ab7e9370f73b8b95"

-- PyAudio, the Python bindings for PortAudio (@main/portaudio): record
-- and play audio streams from Python (through PortAudio's ALSA, JACK and
-- PulseAudio/PipeWire backends), as Arch Linux builds it.

metadata({
	name = "pyaudio",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python bindings for PortAudio",
	website = "https://people.csail.mit.edu/hubert/pyaudio/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hubert Pham",
		website = "https://people.csail.mit.edu/hubert/pyaudio/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pyaudio", pacman = "python-pyaudio", apt = "python3-pyaudio" },
	},
	tags = { "python", "library", "audio" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/P/PyAudio/PyAudio-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
					"zoi:@main/portaudio:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@main/portaudio",
		},
	},
})

local src = "PyAudio-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	-- As Arch Linux: the MIT notice is in the README.
	zlicense(src .. "/README.md", "README")
end

function test()
	-- The packaged version, and the compiled module talking to PortAudio:
	-- it initialises, reports PortAudio's version and lists the host APIs
	-- (no sound device is needed for that).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('PyAudio') == sys.argv[1], version('PyAudio')
import pyaudio
assert pyaudio.get_portaudio_version() >= 1900
p = pyaudio.PyAudio()
assert p.get_host_api_count() >= 1
assert p.get_format_from_width(2) == pyaudio.paInt16
p.terminate()
PY
	]=],
		{ VER = version }
	)
	return true
end
