local version = ZOI.VERSION or "5.48"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"9672504f9473e41ed047bb019f1a003965b3f12e16b77d090e819e094805e42d66d07582402eb9df6be98932161ee6a014a549dbcca9cef10c236b0a3a71a642"
-- Upstream signs releases (key BE04995BA8F90ED0C0C176C471112AB16CB33B3A, Christos Zoulas),
-- but the key is only bound with SHA-1 self-signatures, which Zoi's
-- verifier rejects. The signature was checked with gpg when this hash was
-- recorded; the pinned hash is the trust anchor.

-- As Arch Linux builds it: libseccomp sandboxing, libmagic's man page in
-- section 5, and upstream's tests. Rocky Linux's patches are backports to
-- 5.45 (upstream by 5.48) and Red Hat's own magic entries.

metadata({
	name = "file",
	repo = "core",
	version = version,
	revision = "6",
	debug = { sub_package = true },
	description = "File type identification utility",
	website = "https://www.darwinsys.com/file/",
	license = "BSD-2-Clause-Darwin",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ian Darwin and Christos Zoulas",
		website = "https://www.darwinsys.com/file/",
	},
	bins = { "file" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmagic.so.1" },
		hints = { dnf = "file-libs", pacman = "file" },
	},
	tags = { "c", "cli", "library", "file-type" },
	sources = {
		{
			url = {
				"https://astron.com/pub/file/file-" .. version .. ".tar.gz",
				"https://ftp.astron.com/pub/file/file-" .. version .. ".tar.gz",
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
					"zoi:@core/bzip2",
					"zoi:@core/diffutils",
					"zoi:@core/gcc",
					-- test() compresses a file
					"zoi:@core/gzip",
					"zoi:@core/libseccomp",
					"zoi:@core/make",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bzip2",
			"zoi:@core/glibc",
			"zoi:@core/libseccomp",
			"zoi:@core/xz",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
})

local src = "file-" .. version

function build()
	-- -pthread as Arch Linux: libmagic's vfork use needs libpthread.
	sh.run(
		[[
		cd "$SRC"
		export CFLAGS="${CFLAGS:-} -pthread"
		./configure --prefix=/usr --datadir=/usr/share/file --enable-fsect-man5 --enable-libseccomp
	]],
		{ SRC = src }
	)
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux runs them; then the staged file, with
	-- its staged magic database, recognises a few kinds of file.
	autotools.check(src)
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		f() { "$ROOT/usr/bin/file" -m "$ROOT/usr/share/file/misc/magic.mgc" -b "$@"; }
		"$ROOT/usr/bin/file" --version | grep -F "file-$VER"
		f "$ROOT/usr/bin/file" | grep -q '^ELF 64-bit LSB'
		printf 'hello\n' > file-test.txt
		f file-test.txt | grep -qx 'ASCII text'
		gzip -c file-test.txt > file-test.gz
		f file-test.gz | grep -q '^gzip compressed data'
		f --mime-type file-test.gz | grep -qx 'application/gzip'
		rm file-test.txt file-test.gz
	]],
		{ VER = version }
	)
	return true
end
