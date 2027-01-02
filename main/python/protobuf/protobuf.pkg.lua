local version = ZOI.VERSION or "7.37.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI's sdist (not PGP-signed); the sha256 is the one PyPI publishes for
-- it. Version 7.X is the Python release of Protocol Buffers X, the version of
-- @main/protobuf's protoc: generated code needs a runtime at least as new.
local sha256 = "31850dc4fd9169be656bcf8f02821cf58f952e50470e5d528490e07d0cdf6019"

-- The Protocol Buffers runtime for Python, with its upb-based C extension
-- (google._upb._message). Arch Linux's python-protobuf builds the same
-- module with Bazel, which is not packaged; upstream's sdist builds it with
-- setuptools from the upb sources it carries (upb is part of Protocol
-- Buffers itself, not a separate library). CRIU's crit and pycriu read
-- checkpoint images with it.

metadata({
	name = "protobuf",
	repo = "main/python",
	version = version,
	revision = "1",
	-- No link-time optimisation, as Arch Linux (options=(!lto)).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	debug = { sub_package = true },
	description = "Protocol Buffers runtime library for Python",
	website = "https://protobuf.dev/",
	git = "https://github.com/protocolbuffers/protobuf",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google LLC and the Protocol Buffers contributors",
		website = "https://protobuf.dev/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-protobuf", pacman = "python-protobuf", apt = "python3-protobuf" },
	},
	tags = { "python", "library", "serialization", "protobuf" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/protobuf/protobuf-" .. version .. ".tar.gz",
			sha256 = sha256,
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
})

local src = "protobuf-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged runtime uses its C extension (upb), and a message of the
	-- bundled descriptor types survives serialising and parsing.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
import google.protobuf
from google.protobuf.internal import api_implementation
from google.protobuf import descriptor_pb2
assert google.protobuf.__version__ == sys.argv[1], google.protobuf.__version__
assert api_implementation.Type() == "upb", api_implementation.Type()
m = descriptor_pb2.FileDescriptorProto(name="zoi.proto", package="zoi")
m.message_type.add(name="Berg")
n = descriptor_pb2.FileDescriptorProto.FromString(m.SerializeToString())
assert n.name == "zoi.proto" and n.message_type[0].name == "Berg", n
PY
	]=],
		{ VER = version }
	)
	return true
end
