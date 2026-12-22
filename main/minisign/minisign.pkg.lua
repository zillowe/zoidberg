local version = ZOI.VERSION or "2.0.1"
local sha512 = "b524d023bf8d8ce8df450d519e9ddb75bba5340069f4bb44881257f0e82518bb8fb65fa1380b43bf044b54f8935eed2a12a5b84aba68f95ff6551335dbd3aca6"
-- Upstream's release tarball, pinned by the sha512 Fedora's `sources`
-- publishes for it, and checked against its Minisign signature with Frank
-- Denis's key (the key Fedora's spec verifies it with).

-- minisign, built as Arch Linux builds it: with Zig, on Zig's standard
-- library instead of libsodium (-Dwithout-libsodium), for the baseline CPU
-- of the architecture, optimized for size, with the man page. Upstream
-- has no test suite; test() signs and verifies a file with SLH-DSA and
-- Ed25519 keys, as Arch's check().

metadata({
	name = "minisign",
	repo = "main",
	version = version,
	revision = "1",
	description = "Dead simple tool to sign files and verify digital signatures",
	website = "https://jedisct1.github.io/minisign/",
	git = "https://github.com/jedisct1/minisign",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Frank Denis",
		website = "https://github.com/jedisct1/minisign",
	},
	bins = { "minisign" },
	scope = "system",
	-- Portable: the host provides glibc (its compat table), and in user or
	-- project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "minisign" },
		hints = { dnf = "minisign", pacman = "minisign", apt = "minisign" },
	},
	tags = { "zig", "cli", "signing", "cryptography", "security" },
	sources = {
		{
			url = "https://github.com/jedisct1/minisign/releases/download/"
				.. version
				.. "/minisign-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
			sig = ".minisig",
			keys = { "minisign:RWQf6LRCGA9i53mlYecO4IzT51TGPpvWucNSCh1CBM0QTaLn73Y7GFO3" },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/zig",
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

-- Where package() stages files: the system root in system scope; in user or
-- project scope the package's store directory (Zoi puts shims in front of
-- the programs there).
local function stage_root()
	if ZOI.scope == "system" then
		return LOCATION.ROOT
	end
	return LOCATION.PKGSTORE
end

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- Zig's caches in the build directory.
	cmd(
		[[
		export ZIG_GLOBAL_CACHE_DIR="$PWD/zig-cache"
		cd "minisign-$VER"
		zig build --verbose -Dcpu=baseline -Doptimize=ReleaseSmall -Dwithout-libsodium
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "minisign-$VER"
		install -Dm755 zig-out/bin/minisign "$DEST/usr/bin/minisign"
		install -Dm644 README.md "$DEST/usr/share/doc/minisign/README.md"
	]],
		opts
	)
	zman("minisign-" .. version .. "/share/man/man1/minisign.1")
	zlicense("minisign-" .. version .. "/LICENSE")
end

function test()
	-- As Arch Linux's check(), with the staged minisign: SLH-DSA and
	-- Ed25519 key pairs without passwords sign a file that verifies, and a
	-- changed file does not.
	cmd(
		[=[
		M="$ROOT/usr/bin/minisign"
		w="$(mktemp -d "$PWD/minisign-test.XXXXXX")"
		cd "$w"
		"$M" -v | grep -qF "$VER"
		echo 'ohai!' > msg.txt
		"$M" -GW -p slh.pub -s slh.sec
		"$M" -S -s slh.sec -m msg.txt
		"$M" -V -p slh.pub -m msg.txt -x msg.txt.minisig2
		"$M" -GWE -p ed.pub -s ed.sec
		"$M" -S -s ed.sec -m msg.txt
		"$M" -V -p ed.pub -m msg.txt -x msg.txt.minisig
		echo 'tampered' >> msg.txt
		if "$M" -V -p ed.pub -m msg.txt -x msg.txt.minisig; then
			echo "minisign accepted a changed file" >&2
			exit 1
		fi
		cd /
		rm -rf "$w"
	]=],
		opts
	)
	return true
end
