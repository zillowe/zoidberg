local version = ZOI.VERSION or "1.8.0"
local sha512 = "f2d3a16fa39758ef423081728667eb868a52c71616b147b05f542e4568e690d0133dafb5d82fee6f624415ee57a274b80fb831dca561b482e0e1b20267ef1035"
-- The hash matches Alpine Linux's APKBUILD.
-- Release signing keys, listed as valid keys by Arch Linux.
local signing_keys = {
	"19ABF04E6A23E1A562041CA7CB203176838B7194", -- Paul Dreik, rdfind's author
	"CC3C51BA88205B19728A6F07C9D9A0EA44EAE0EB", -- Paul Dreik's other key
}

metadata({
	name = "rdfind",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Redundant data find - a program that finds duplicate files",
	website = "https://rdfind.pauldreik.se/",
	git = "https://github.com/pauldreik/rdfind",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Paul Dreik",
		website = "https://github.com/pauldreik/rdfind",
	},
	bins = { "rdfind" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "rdfind" },
		hints = { dnf = "rdfind", pacman = "rdfind" },
	},
	tags = { "cpp", "cli", "duplicates", "filesystem" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/nettle",
					"zoi:@core/xxhash",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/nettle",
			"zoi:@core/xxhash",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "rdfind-" .. version } }

function prepare()
	local tarball = "rdfind-" .. version .. ".tar.gz"
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "https://rdfind.pauldreik.se/rdfind-$VER.tar.gz" -o "rdfind-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "https://rdfind.pauldreik.se/rdfind-$VER.tar.gz.asc" -o "rdfind-$VER.tar.gz.asc"
		echo "$SHA512  rdfind-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local verified = false
	for _, fpr in ipairs(signing_keys) do
		local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. fpr .. ".asc"
		if verifySignature(tarball, tarball .. ".asc", key) then
			verified = true
			break
		end
	end
	if not verified then
		error("bad upstream signature on " .. tarball)
	end
	cmd(
		[[
		tar -xf "rdfind-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		# As Arch Linux (bootstrap.sh): a current configure; the release's
		# falls back to C++11 with GCC 16, and rdfind needs C++17.
		autoreconf -fi
		./configure --prefix=/usr
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		make DESTDIR="$ROOT" install
		install -D -m644 -t "$ROOT/usr/share/doc/rdfind" AUTHORS ChangeLog README* TODO
	]],
		opts
	)
	zlicense("rdfind-" .. version .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux's check() runs them; then the staged
	-- rdfind deletes one of two identical files and keeps a different one.
	cmd(
		[[
		make -C "$TOP" check
		w="$(mktemp -d "$PWD/rdfind-test.XXXXXX")"
		mkdir "$w/d"
		echo zoidberg > "$w/d/a"
		echo zoidberg > "$w/d/b"
		echo other > "$w/d/c"
		(cd "$w" && "$ROOT/usr/bin/rdfind" -deleteduplicates true d >/dev/null)
		test "$(ls "$w/d" | wc -l)" = 2
		test -f "$w/d/c"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
