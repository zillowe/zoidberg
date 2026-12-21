local version = ZOI.VERSION or "26.15.0"
local once = REQUIRE("once")
local sha512 = "07c2a1cbcc805622a632725ce2ad949abccdc4553c80352745a5cfd1f71c8a46f50eeefaf9c3bd695c14de42c23876b96525e594ef29c3f0bf6d518f1f148d74"
-- Node.js publishes sha256 checksums only, in SHASUMS256.txt, signed by the
-- releaser. The sha512 pinned here is Gentoo's (its Manifest for
-- node-v26.15.0.tar.xz); prepare() also checks the tarball against the
-- signed SHASUMS256.txt, so both upstream's signature and the pinned hash
-- must match.
--
-- 26.15.0 was released (and SHASUMS256.txt signed) by Antoine du Hamel,
-- whose key is listed among the releasers in the release's README.md and
-- was taken from github.com/nodejs/release-keys. Releases are signed by
-- different releasers: a version update may need the signer's key added
-- (see SHASUMS256.txt.sig).
local signing_key = "5BE8A3F6C8A5C01D106C0AD820B1A390B168D356"
-- The release's signed SHASUMS256.txt.
local sums_sha512 = "2153fb9095718897c8c1edb17037375ab1f4a11886c655adf2c95505d30b088e0ce59ca04fd730857185ce24491622ed24af92b576536ba9e4b5e8278f742eea"

-- As Arch Linux's nodejs, but with npm (bundled in the tarball, as Node.js
-- itself installs it) as a sub-package, and the headers split off for
-- building native addons.
metadata({
	name = "nodejs",
	repo = "core",
	version = version,
	revision = "4",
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
					"zoi:@core/brotli:dev",
					"zoi:@core/c-ares",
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
					"zoi:@main/abseil-cpp:dev",
					"zoi:@main/ada:dev",
					"zoi:@main/simdjson:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/brotli:libs",
			"zoi:@core/c-ares",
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
			"zoi:@main/abseil-cpp",
			"zoi:@main/ada",
			"zoi:@main/simdjson",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/brotli:libs",
					"zoi:@core/c-ares",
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
					"zoi:@main/abseil-cpp",
					"zoi:@main/ada",
					"zoi:@main/simdjson",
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
	-- Once: the tarball is removed afterwards, and every sub-package's run
	-- calls prepare().
	once.run("prepared", function()
		cmd(
			[[
			grep "  node-v$VER.tar.xz\$" SHASUMS256.txt | sha256sum -c -
			rm "node-v$VER.tar.xz"
		]],
			opts
		)
	end)
	if not UTILS.FS.exists("node-v" .. version .. "/configure") then
		error("could not unpack " .. tarball)
	end
end

function build()
	-- Configured as Arch Linux does, against every library Zoi packages,
	-- abseil included (main/abseil-cpp, the version Arch Linux builds
	-- against), and ada and simdjson (@main/ada, @main/simdjson, as Arch
	-- Linux; same major versions as the tarball's copies). simdutf, llhttp
	-- and V8 stay the bundled ones, as Arch Linux (c-ares is the system's). No LTO
	-- (Arch uses it): it makes the build far longer and needs much more
	-- memory. npm is kept (Arch builds --without-npm and packages it
	-- separately).
	-- Built and installed once, for the three sub-packages' runs.
	once.run("built", function()
		cmd(
			[[
			cd "node-v$VER"
			./configure \
				--ninja \
				--prefix=/usr \
				--with-intl=system-icu \
				--v8-enable-temporal-support \
				--shared-abseil \
				--shared-ada \
				--shared-brotli \
				--shared-cares \
				--shared-ffi \
				--shared-libuv \
				--shared-nghttp2 \
				--shared-nghttp3 \
				--shared-ngtcp2 \
				--shared-openssl \
				--shared-simdjson \
				--shared-zlib \
				--shared-zstd
			make -j"$(nproc)"
			# Installed once into the build directory; package() splits it.
			make install DESTDIR="$PWD/../node-install"
		]],
			opts
		)
	end)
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
		-- Part of upstream's JavaScript tests, from the build tree: Arch
		-- Linux runs make test-only (every suite, plus the C++ and addon
		-- tests), which with this build does not fit a three-hour CI job.
		-- These are the subsystems that use the system libraries Node.js is
		-- built against here: crypto and tls (OpenSSL), http2 and quic
		-- (nghttp2, ngtcp2, nghttp3), zlib (zlib, brotli, zstd), intl (ICU),
		-- fs and child-process (libuv) and dns (libuv, c-ares). Arch's
		-- skipped tests are skipped too (the http2 ones exercise behaviour
		-- of a bundled nghttp2 the system one lacks). Then the staged node.
		local skipped = table.concat({
			"parallel/test-http-outgoing-end-cork",
			"parallel/test-http2-client-set-priority",
			"parallel/test-http2-client-unescaped-path",
			"parallel/test-http2-max-invalid-frames",
			"parallel/test-http2-misbehaving-flow-control",
			"parallel/test-http2-misbehaving-flow-control-paused",
			"parallel/test-http2-multi-content-length",
			"parallel/test-http2-priority-event",
			"parallel/test-http2-reset-flood",
			"parallel/test-tls-ocsp-callback",
			"parallel/test-blocklist",
			"parallel/test-snapshot-reproducible",
		}, ",")
		cmd(
			[=[
			(
				cd "node-v$VER"
				env -u TERM python3 tools/test.py -j "$(nproc)" --mode=release \
					-p dots --flaky-tests=dontcare --skip-tests="$SKIP" \
					crypto tls http2 quic zlib intl fs child-process dns
			)
			"$ROOT/usr/bin/node" --version | grep -qxF "v$VER"
			# The system's c-ares (dns).
			readelf -d "$ROOT/usr/bin/node" | grep -q 'libcares'
			# The system's Abseil, ada and simdjson.
			readelf -d "$ROOT/usr/bin/node" | grep -q 'libabsl_'
			readelf -d "$ROOT/usr/bin/node" | grep -q 'libada'
			readelf -d "$ROOT/usr/bin/node" | grep -q 'libsimdjson'
			"$ROOT/usr/bin/node" -e '
const assert = require("assert");
assert.strictEqual(new Intl.NumberFormat("de-DE").format(1234.5), "1.234,5");
assert.strictEqual(new URL("../c?q#f", "HTTPS://B\u00fccher.Example/a/b").href,
	"https://xn--bcher-kva.example/c?q#f");
const fs = require("fs"), path = require("path"), os = require("os");
const pkg = fs.mkdtempSync(path.join(os.tmpdir(), "zoi-node-"));
fs.writeFileSync(path.join(pkg, "package.json"), JSON.stringify({ name: "p", main: "m.js" }));
fs.writeFileSync(path.join(pkg, "m.js"), "module.exports = 42;");
assert.strictEqual(require(pkg), 42);
fs.rmSync(pkg, { recursive: true });
assert.strictEqual(require("crypto").createHash("sha256").update("abc").digest("hex"),
	"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
const zlib = require("zlib");
for (const [c, d] of [["gzipSync", "gunzipSync"], ["brotliCompressSync", "brotliDecompressSync"], ["zstdCompressSync", "zstdDecompressSync"]])
	assert.strictEqual(zlib[d](zlib[c]("zoi")).toString(), "zoi");
'
		]=],
			{ check = true, env = { VER = version, SKIP = skipped } }
		)
	end
	return true
end
