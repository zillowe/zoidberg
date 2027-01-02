local version = ZOI.VERSION or "2.63"
local sha512 = "bb5fd03a4eb15a3953a0e1c75ffb89d6a45171b7e18b806a906b257658b28ab657dc640c371d0b157038a63ff893bdaa79220e72499ad3a8263580e4e38368da"
-- Upstream publishes no signature; this is GitHub's archive of the v<version>
-- tag (no "r" suffix since 2.60), as Gentoo builds it. The hash matches
-- Gentoo's Manifest.

metadata({
	name = "uasm",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A free MASM-compatible assembler based on JWasm",
	website = "https://www.terraspace.co.uk/uasm.html",
	git = "https://github.com/Terraspace/UASM",
	license = "Watcom-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The UASM developers",
		website = "https://github.com/Terraspace/UASM",
	},
	bins = { "uasm", "uasm-nocolor" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "uasm" },
		hints = { pacman = "uasm" },
	},
	tags = { "c", "cli", "assembler" },
	sources = {
		{
			-- Since 2.60 the makefiles need no patches (Gentoo dropped its own) and
			-- no longer strip.
			url = "https://github.com/Terraspace/UASM/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "uasm-" .. version .. ".tar.gz",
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
			"zoi:@core/sed",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, TOP = "UASM-" .. version } }

function build()
	cmd(
		[[
		cd "$TOP"
		# As Gentoo: the makefile sets the language and warning flags itself.
		make -f Makefile-Linux-GCC-64.mak CFLAGS="-O2"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		install -D -m755 GccUnixR/uasm "$ROOT/usr/bin/uasm"
		# Arch Linux's wrapper that turns colored output off.
		install -D -m755 "$PKGLUADIR/files/uasm-nocolor" "$ROOT/usr/bin/uasm-nocolor"
		install -D -m644 -t "$ROOT/usr/share/doc/uasm" ./*.txt Doc/*.txt
	]],
		opts
	)
	zlicense("UASM-" .. version .. "/License.txt")
end

function test()
	-- The staged uasm assembles a MASM-syntax procedure into an ELF64
	-- object that exports it.
	cmd(
		[[
		w="$(mktemp -d "$PWD/uasm-test.XXXXXX")"
		cat > "$w/t.asm" <<'ASM'
.code
zoi_answer proc
	mov eax, 42
	ret
zoi_answer endp
public zoi_answer
end
ASM
		"$ROOT/usr/bin/uasm" -q -elf64 -Fo"$w/t.o" "$w/t.asm"
		readelf -h "$w/t.o" | grep -q 'ELF64'
		readelf -s "$w/t.o" | grep -q 'GLOBAL.*zoi_answer'
		rm -rf "$w"
	]],
		opts
	)
	return true
end
