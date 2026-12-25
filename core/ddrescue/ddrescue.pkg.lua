local version = ZOI.VERSION or "1.30"
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest and Arch Linux's PKGBUILD (sha512).
local sha512 =
	"b542ca20da2c0e9a87803b06db13026e036976f9cba18b94332fa8b97b2ac7062b0117dce768ab9c27094511911864d942b0490cfc13a32656cb405c74996227"
-- Upstream signs releases (Antonio Diaz Diaz,
-- 1D41C14B272A2219A739FA4F8FE99503132D7742, listed by Arch Linux), but with
-- a DSA-1024 key, which Zoi's verifier (Sequoia's standard policy) rejects.
-- The pinned hash is the trust anchor.

-- As Arch Linux builds it, with upstream's checks. Rocky Linux does not
-- ship ddrescue.

metadata({
	name = "ddrescue",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "GNU data recovery tool",
	website = "https://www.gnu.org/software/ddrescue/ddrescue.html",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Antonio Diaz Diaz",
		website = "https://www.gnu.org/software/ddrescue/",
	},
	bins = { "ddrescue", "ddrescuelog" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ddrescue" },
		hints = { dnf = "ddrescue", pacman = "ddrescue" },
	},
	tags = { "cpp", "cli", "storage", "recovery" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/ddrescue/ddrescue-" .. version .. ".tar.lz",
				"https://mirrors.kernel.org/gnu/ddrescue/ddrescue-" .. version .. ".tar.lz",
				"https://ftp.gnu.org/gnu/ddrescue/ddrescue-" .. version .. ".tar.lz",
			},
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
					"zoi:@core/lzip",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

local src = "ddrescue-" .. version

function prepare()
	-- Zoi does not unpack lzip tarballs.
	sh.run([[tar --lzip -xf "$SRC.tar.lz"]], { SRC = src })
end

function build()
	-- As Arch Linux: the hand-written configure script only takes the
	-- build's flags as arguments.
	sh.run(
		[[
		cd "$SRC"
		./configure --prefix=/usr \
			CPPFLAGS="${CPPFLAGS:-}" \
			CXXFLAGS="${CXXFLAGS:-}" \
			LDFLAGS="${LDFLAGS:-}"
		make -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install install-man
		rm -f "$ROOT/usr/share/info/dir"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/AUTHORS")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README")
end

function test()
	-- Upstream's checks (rescues of test files with simulated errors);
	-- then the staged ddrescue copies a file in two passes, resuming from
	-- its map file, and ddrescuelog reports it all rescued.
	sh.run([[make -C "$SRC" check]], { SRC = src })
	sh.run(
		[[
		b="$ROOT/usr/bin"
		"$b/ddrescue" --version | grep -F "$VER"
		w="$(mktemp -d "$PWD/ddrescue-test.XXXXXX")"
		head -c 262144 /dev/urandom > "$w/in.bin"
		"$b/ddrescue" -q -s 131072 "$w/in.bin" "$w/out.bin" "$w/map"
		"$b/ddrescue" -q "$w/in.bin" "$w/out.bin" "$w/map"
		cmp "$w/in.bin" "$w/out.bin"
		"$b/ddrescuelog" -D "$w/map"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
