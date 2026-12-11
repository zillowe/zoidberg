local version = ZOI.VERSION or "26.14.0"
local sha512 = "1160b4faff4baaadc204a6055a028c06b84f2f2744b87ef7a27151c6f457c05f7241f3bca4c33cc392f8d59a338c46e7391572e8e64f4baaa40f60b5daaee5da"
-- Node.js publishes sha256 checksums only, in SHASUMS256.txt, signed by the
-- releaser. The sha512 pinned here is Gentoo's (its Manifest for
-- node-v26.14.0.tar.xz); prepare() also checks the tarball against the
-- signed SHASUMS256.txt, so both upstream's signature and the pinned hash
-- must match.
--
-- 26.14.0 was released (and SHASUMS256.txt signed) by Antoine du Hamel,
-- whose key is listed among the releasers in the release's README.md and
-- was taken from github.com/nodejs/release-keys. Releases are signed by
-- different releasers: a version update may need the signer's key added
-- (see SHASUMS256.txt.sig).
local signing_key = "5BE8A3F6C8A5C01D106C0AD820B1A390B168D356"
-- The release's signed SHASUMS256.txt.
local sums_sha512 = "6619459f7e6d529755fc06cba0e96d3c1e8e97c6317e65fbf91d45b9035aa759d45212d47f85e0a136d89b4d2f30387d3ed63bfc8ac92646bb230e142155dc77"

-- As Arch Linux's nodejs, but with npm (bundled in the tarball, as Node.js
-- itself installs it) as a sub-package, and the headers split off for
-- building native addons.
metadata({
	name = "nodejs",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Evented I/O for V8 javascript",
	website = "https://nodejs.org/",
	git = "https://github.com/nodejs/node",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "OpenJS Foundation and Node.js contributors",
		website = "https://nodejs.org/",
	},
	sub_bins = {
		main = { "node" },
		npm = { "npm", "npx" },
	},
	provides = { "node" },
	sub_provides = {
		npm = { "npm" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- V8 alone is a large C++ build.
		tags = {
			["linux-amd64"] = "saas-linux-xlarge-amd64",
			linux = "saas-linux-xlarge-amd64",
		},
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "node" },
			hints = { dnf = "nodejs", pacman = "nodejs" },
		},
		npm = {
			commands = { "npm" },
			hints = { dnf = "nodejs-npm" },
		},
	},
	sub_packages = { "main", "npm", "dev" },
	main_subs = { "main" },
	tags = { "javascript", "runtime", "v8" },
	sources = {
		{
			url = "https://nodejs.org/dist/v" .. version .. "/node-v" .. version .. ".tar.xz",
			sha512 = sha512,
			keep = true,
		},
		{
			url = "https://nodejs.org/dist/v" .. version .. "/SHASUMS256.txt",
			sha512 = sums_sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/brotli",
					"zoi:@core/gcc",
					"zoi:@core/icu",
					"zoi:@core/libffi",
					"zoi:@core/libnghttp2",
					"zoi:@core/libnghttp3",
					"zoi:@core/libngtcp2",
					"zoi:@core/libuv",
					"zoi:@core/make",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- V8's Temporal support is written in Rust (temporal_rs,
					-- vendored in the tarball).
					"zoi:@core/rust",
					"zoi:@core/tar",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/brotli",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/icu",
			"zoi:@core/libffi",
			"zoi:@core/libnghttp2",
			"zoi:@core/libnghttp3",
			"zoi:@core/libngtcp2",
			"zoi:@core/libuv",
			"zoi:@core/openssl",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/brotli",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/icu",
					"zoi:@core/libffi",
					"zoi:@core/libnghttp2",
					"zoi:@core/libnghttp3",
					"zoi:@core/libngtcp2",
					"zoi:@core/libuv",
					"zoi:@core/openssl",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
			npm = {
				required = {
					"zoi:@core/nodejs",
				},
				-- node-gyp, for packages with native addons.
				optional = {
					"zoi:@core/nodejs:dev: build native addons",
					"zoi:@core/gcc: build native addons",
					"zoi:@core/make: build native addons",
					"zoi:@core/python: build native addons",
				},
			},
			dev = {
				required = {
					"zoi:@core/nodejs",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	local tarball = "node-v" .. version .. ".tar.xz"
	-- The pinned tarball is also the one the signed SHASUMS256.txt names.
	cmd(
		[[
		grep "  node-v$VER.tar.xz\$" SHASUMS256.txt | sha256sum -c -
		rm "node-v$VER.tar.xz"
	]],
		opts
	)
	if not UTILS.FS.exists("node-v" .. version .. "/configure") then
		error("could not unpack " .. tarball)
	end
end

function build()
	-- Configured as Arch Linux does, against every library Zoi packages.
	-- abseil, ada, c-ares and simdjson are not packaged, so the copies in
	-- the tarball are used. No LTO (Arch uses it): it makes the build far
	-- longer and needs much more memory. npm is kept (Arch builds
	-- --without-npm and packages it separately).
	cmd(
		[[
		cd "node-v$VER"
		./configure \
			--ninja \
			--prefix=/usr \
			--with-intl=system-icu \
			--v8-enable-temporal-support \
			--shared-brotli \
			--shared-ffi \
			--shared-libuv \
			--shared-nghttp2 \
			--shared-nghttp3 \
			--shared-ngtcp2 \
			--shared-openssl \
			--shared-zlib \
			--shared-zstd
		make -j"$(nproc)"
		# Installed once into the build directory; package() splits it.
		make install DESTDIR="$PWD/../node-install"
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "main"
	local src = "node-v" .. version

	if sub == "main" or sub == "" then
		cmd(
			[[
			inst="$PWD/node-install"
			install -Dm755 "$inst/usr/bin/node" "$ROOT/usr/bin/node"
			if [ -d "$inst/usr/share/doc/node" ]; then
				mkdir -p "$ROOT/usr/share/doc"
				cp -a "$inst/usr/share/doc/node" "$ROOT/usr/share/doc/"
			fi
			if [ -d "$inst/usr/share/systemtap" ]; then
				mkdir -p "$ROOT/usr/share"
				cp -a "$inst/usr/share/systemtap" "$ROOT/usr/share/"
			fi
		]],
			opts
		)
		zman(src .. "/doc/node.1")
		zlicense(src .. "/LICENSE")
	elseif sub == "npm" then
		-- npm and npx are the symlinks Node.js installs, into its bundled
		-- npm in /usr/lib/node_modules.
		cmd(
			[[
			inst="$PWD/node-install"
			mkdir -p "$ROOT/usr/lib/node_modules" "$ROOT/usr/bin"
			cp -a "$inst/usr/lib/node_modules/npm" "$ROOT/usr/lib/node_modules/"
			cp -a "$inst/usr/bin/npm" "$inst/usr/bin/npx" "$ROOT/usr/bin/"
		]],
			opts
		)
		zman(src .. "/deps/npm/man/man1")
		zman(src .. "/deps/npm/man/man5")
		zman(src .. "/deps/npm/man/man7")
		zlicense(src .. "/deps/npm/LICENSE")
	elseif sub == "dev" then
		cmd(
			[[
			inst="$PWD/node-install"
			mkdir -p "$ROOT/usr/include"
			cp -a "$inst/usr/include/node" "$ROOT/usr/include/"
		]],
			opts
		)
		zlicense(src .. "/LICENSE")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "npm" then
		-- npm runs on the node built here, from the build directory.
		cmd(
			[[
			PATH="$PWD/node-install/usr/bin:$PATH"
			node "$ROOT/usr/lib/node_modules/npm/bin/npm-cli.js" --version
		]],
			opts
		)
	elseif sub == "dev" then
		cmd([[test -f "$ROOT/usr/include/node/node.h"]], opts)
	else
		cmd(
			[[
			"$ROOT/usr/bin/node" --version
			"$ROOT/usr/bin/node" -e 'require("assert").strictEqual(1 + 1, 2); new Intl.DateTimeFormat("ar").format(0); require("crypto").createHash("sha256")'
		]],
			opts
		)
	end
	return true
end
