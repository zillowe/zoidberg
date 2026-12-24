local version = ZOI.VERSION or "3.0.25.02.14"
local sh = REQUIRE("sh")
-- GitHub's archive of the 3.0.25.02.14 tag, pinned by Arch Linux's
-- sha256sums. Upstream publishes no signature.
local sha256 = "48b77dc33315e6f760791a2984f98ea4bff28504ff37d460d8291585f49fcd3a"

-- As Arch Linux: clinfo, built against @core/ocl-icd's OpenCL loader, with
-- its manual page.

metadata({
	name = "clinfo",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Simple OpenCL application that enumerates all available platform and device properties",
	website = "https://github.com/Oblomov/clinfo",
	git = "https://github.com/Oblomov/clinfo",
	license = "CC0-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Giuseppe Bilotta",
		website = "https://github.com/Oblomov/clinfo",
	},
	bins = { "clinfo" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "clinfo" },
		hints = { dnf = "clinfo", pacman = "clinfo", apt = "clinfo" },
	},
	tags = { "c", "cli", "opencl", "gpu" },
	sources = {
		{
			url = "https://github.com/Oblomov/clinfo/archive/" .. version .. "/clinfo-" .. version .. ".tar.gz",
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
					"zoi:@core/make",
					"zoi:@core/ocl-icd:dev",
					"zoi:@core/opencl-headers",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/ocl-icd",
		},
	},
	test = {
		required = {
			-- Rusticl, the OpenCL platform test() lists
			"zoi:@main/mesa:opencl",
		},
	},
})

local src = "clinfo-" .. version

function build()
	sh.run([[make -C "$SRC"]], { SRC = src })
end

function package()
	sh.run(
		[[
		install -Dm755 "$SRC/clinfo" -t "$ROOT/usr/bin/"
		install -Dm644 "$SRC/man1/clinfo.1" -t "$ROOT/usr/share/man/man1/"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged clinfo lists Rusticl's platform and its llvmpipe device.
	sh.run([[
		RUSTICL_ENABLE=llvmpipe "$ROOT/usr/bin/clinfo" -l | grep -q 'rusticl'
		RUSTICL_ENABLE=llvmpipe "$ROOT/usr/bin/clinfo" -l | grep -q 'llvmpipe'
	]])
	return true
end
