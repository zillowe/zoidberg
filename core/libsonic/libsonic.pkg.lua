local version = ZOI.VERSION or "0.2.0.r83.gfbf75c3"
local commit = "fbf75c3d6d846bad3bb3d456cbc5d07d9fd8c104"
local sha512 = "87d270cca7f513a0de2cd40a88c58eb139856d042c210e01740fede72c16daabdcf8cd3eb66949a0c532701421ed3e0d846a273168f1f87c996762a05b91e402"
-- Upstream's last release is 0.2.0 (tag release-0.2.0); this is the later
-- commit eSpeak NG's build pins (cmake/deps.cmake) and is tested with. The
-- source is GitHub's archive of it, pinned by hash (upstream does not sign).

metadata({
	name = "libsonic",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Simple library to speed up or slow down speech",
	website = "https://github.com/waywardgeek/sonic",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Bill Cox",
		website = "https://github.com/waywardgeek/sonic",
	},
	bins = { "sonic" },
	provides = { "libsonic.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libsonic.so.0" },
		hints = { dnf = "sonic" },
	},
	tags = { "c", "library", "audio", "speech", "accessibility" },
	sources = {
		{
			url = "https://github.com/waywardgeek/sonic/archive/" .. commit .. ".tar.gz",
			name = "sonic-" .. commit .. ".tar.gz",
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
					"zoi:@core/make",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { COMMIT = commit } }

function prepare()
	cmd(
		[[
		cd "sonic-$COMMIT"
		patch -Np1 -i "$PKGLUADIR/patches/0001-versioned-soname.patch"
	]],
		opts
	)
end

function build()
	-- The Makefile takes CFLAGS and LDFLAGS from the environment (adding its
	-- own warnings, -fPIC and -pthread).
	cmd(
		[[
		cd "sonic-$COMMIT"
		make -j"$(nproc)" sonic libsonic.so.0.3.0 libsonic.a
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "sonic-$COMMIT"
		make DESTDIR="$ROOT" PREFIX=/usr install
		# The static library is only for building into other programs.
		rm -f "$ROOT/usr/lib/libsonic.a"
		install -Dm644 sonic.1 "$ROOT/usr/share/man/man1/sonic.1"
	]],
		opts
	)

	zlicense("sonic-" .. commit .. "/LICENSE")
end

function test()
	-- Upstream's check: speed a recording up twice.
	cmd(
		[[
		cd "sonic-$COMMIT"
		./sonic -s 2.0 ./samples/talking.wav ./test.wav
		test -s ./test.wav
		readelf -d "$ROOT/usr/lib/libsonic.so.0.3.0" | grep -q 'SONAME.*libsonic.so.0\]'
	]],
		opts
	)
	return true
end
