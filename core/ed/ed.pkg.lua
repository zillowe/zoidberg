local version = ZOI.VERSION or "1.22.6"
local sh = REQUIRE("sh")
local sha512 =
	"50917800c9a27cc3eb131b79f3833b0090ff99fe9cf78f639d706db4bb1eb6568517c04911576a6f1f23e9b1fa5364af1bf2ca50091b7a84d15daa6f30249191"
-- Upstream signs releases with SHA-1 signatures, which Zoi's signature
-- policy (Sequoia's standard policy) rejects. The release is pinned by the
-- hash instead, which matches Arch Linux's checksum; the signature was
-- checked with GnuPG against Antonio Diaz Diaz's key
-- (1E5AEE0B18C0DEB45D64AA0325B62C9821501AA0) when the hash was pinned.

-- As Arch Linux builds it, with upstream's checks. Rocky Linux (1.20) builds
-- it without patches too.

metadata({
	name = "ed",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A POSIX-compliant line-oriented text editor",
	website = "https://www.gnu.org/software/ed/ed.html",
	-- The sources say "version 2 of the License, or (at your option) any
	-- later version" (Arch lists GPL-2.0-only).
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Antonio Diaz Diaz",
		website = "https://www.gnu.org/software/ed/ed.html",
	},
	bins = { "ed", "red" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ed" },
		hints = { dnf = "ed", pacman = "ed" },
	},
	tags = { "c", "cli", "editor" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/ed/ed-" .. version .. ".tar.lz",
				"https://mirrors.kernel.org/gnu/ed/ed-" .. version .. ".tar.lz",
				"https://ftp.gnu.org/gnu/ed/ed-" .. version .. ".tar.lz",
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

local src = "ed-" .. version

function prepare()
	-- Zoi does not unpack lzip tarballs.
	sh.run([[tar --lzip -xf "$SRC.tar.lz"]], { SRC = src })
end

function build()
	-- Arch Linux's options: the hand-written configure script only takes
	-- the build's flags as arguments.
	sh.run(
		[[
		cd "$SRC"
		./configure \
			--prefix=/ \
			--bindir=/usr/bin \
			--mandir=/usr/share/man \
			--infodir=/usr/share/info \
			"CPPFLAGS=${CPPFLAGS:-}" \
			"CFLAGS=${CFLAGS:-}" \
			"LDFLAGS=${LDFLAGS:-}"
		make -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		rm -f "$ROOT/usr/share/info/dir"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's checks, as Arch Linux runs them; then the staged ed and
	-- red edit a file with a script.
	sh.run([[make -C "$SRC" check]], { SRC = src })
	sh.run([[
		printf 'a\nhello\n.\np\nq\n' | "$ROOT/usr/bin/ed" -s | grep -qx hello
		printf 'one\ntwo\nthree\n' > ed-test.txt
		printf '2d\n,s/one/ONE/\nw\nq\n' | "$ROOT/usr/bin/ed" -s ed-test.txt
		test "$(cat ed-test.txt)" = "$(printf 'ONE\nthree')"
		printf ',p\nq\n' | "$ROOT/usr/bin/red" -s ed-test.txt | grep -qx three
		rm ed-test.txt
	]])
	return true
end
