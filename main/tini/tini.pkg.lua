local version = ZOI.VERSION or "0.19.0"
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.19.0 tag, pinned by hash (upstream signs only
-- its binaries); it matches Fedora's sources and Alpine Linux's APKBUILD
-- (sha512).
local sha512 =
	"1fa85b56e2c6085ea474f251928e7a40510d92aeef60b3c145b0496969c1b5df86835d143cb91ef5b4bf4da63fa8a56947cc39a4276e4b72faa57276d432b292"

-- tini, a minimal init for containers, which Docker starts them with for
-- `docker run --init`. As Arch Linux and Fedora: the program and the static
-- tini-static, which runs inside of containers of any distribution.

metadata({
	name = "tini",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tiny but valid init for containers",
	website = "https://github.com/krallin/tini",
	git = "https://github.com/krallin/tini",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Orozco",
		website = "https://github.com/krallin/tini",
	},
	bins = { "tini", "tini-static" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "tini" },
		hints = { dnf = "tini tini-static", apt = "tini" },
	},
	tags = { "c", "containers", "init" },
	sources = {
		{
			url = "https://github.com/krallin/tini/archive/v" .. version .. ".tar.gz",
			name = "tini-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "tini-" .. version

function build()
	-- It declares support for CMake 2.8, which CMake 4 dropped.
	sh.run([[
		cmake -S "$SRC" -B build -G Ninja \
			-DCMAKE_BUILD_TYPE=None \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_POLICY_VERSION_MINIMUM=3.5
		cmake --build build --target tini tini-static
	]], { SRC = src })
end

function package()
	sh.run([[install -Dm755 -t "$ROOT/usr/bin" build/tini build/tini-static]])
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream's tests need Docker. Both programs (as subreapers, they are
	-- not PID 1 here) pass on a command's exit code.
	sh.run([[
		for t in tini tini-static; do
			"$ROOT/usr/bin/$t" --version | grep -qF "tini version $VER"
			rc=0
			"$ROOT/usr/bin/$t" -s -- sh -c 'exit 7' || rc=$?
			test "$rc" = 7
		done
		if readelf -l "$ROOT/usr/bin/tini-static" | grep -q INTERP; then exit 1; fi
	]], { VER = version })
	return true
end
