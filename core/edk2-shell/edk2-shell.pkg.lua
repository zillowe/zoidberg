local version = ZOI.VERSION or "202608"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archives of the edk2 release tag and of brotli 1.2.1 (the
-- submodule edk2's BaseTools build), as Gentoo pins them; the hashes match
-- Gentoo's Manifest. Upstream publishes no signatures.
local sha512 =
	"1f59215623dc9686102c18738c5cbb20d859708d49c2ea3be74cb692f414b74285671742cd9cf79706b6dccc72258e01645a2ec3ac84a9bb53f036284f165dd2"
-- MIPI SyS-T, the submodule MdePkg's trace library builds with, at the
-- commit edk2's tag pins (Gentoo's archive and hash).
local mipisyst_commit = "370b5944c046bab043dd8b133727b2135af7747a"
local mipisyst_sha512 =
	"de6888577ceab7ab6915d792f3c48248cfa53357ccd310fc7f7eae4d25a932de8c7c23e5b898c9ebf61cf86cb538277273f2eb131a628b3bf0d46c9a3b9b6686"
local brotli_version = "1.2.1"
local brotli_sha512 =
	"460591287d428c8b5a8a2766b5b424d14501fcda12c7118b8f3cc4bfae44b90ac75ca156557f07b6e22542612724d904533e5f70019be07dbbb604c46f03ab69"

-- The UEFI Shell from TianoCore's EDK II, as Arch Linux's edk2-shell: the
-- minimal and the full shell for x86_64 UEFI in /usr/share/edk2-shell/x64
-- (the Parlex live ISO's boot menu offers it). Built with Arch's options
-- (no -Werror), and with Rocky Linux's fix (as a build option rather than
-- its patch file): ShellPkg built without MMX and SSE, which otherwise
-- crash it with Invalid Opcode on some firmware (RHEL-257729). The edk2 tag
-- is Gentoo's, whose hashes this pins.

metadata({
	name = "edk2-shell",
	repo = "core",
	version = version,
	revision = "1",
	description = "The UEFI Shell from TianoCore EDK II",
	website = "https://www.tianocore.org/",
	git = "https://github.com/tianocore/edk2",
	license = "BSD-2-Clause-Patent",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "TianoCore and the EDK II contributors",
		website = "https://www.tianocore.org/",
	},
	-- UEFI applications, not programs for this system: nothing to strip.
	debug = { strip = "none" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "firmware", "uefi", "shell" },
	sources = {
		{
			url = "https://github.com/tianocore/edk2/archive/refs/tags/edk2-stable" .. version .. ".tar.gz",
			name = "edk2-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/google/brotli/archive/v" .. brotli_version .. ".tar.gz",
			name = "brotli-" .. brotli_version .. ".tar.gz",
			sha512 = brotli_sha512,
		},
		{
			url = "https://github.com/MIPI-Alliance/public-mipi-sys-t/archive/" .. mipisyst_commit .. ".tar.gz",
			name = "mipi-sys-t-" .. mipisyst_commit .. ".tar.gz",
			sha512 = mipisyst_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acpica",
					"zoi:@core/binutils",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/nasm",
					"zoi:@core/python",
					-- libuuid, for BaseTools
					"zoi:@core/util-linux",
				},
			},
		},
	},
})

local src = "edk2-edk2-stable" .. version
-- The shells' file names in edk2's build tree (ShellPkg's GUIDs).
local minimal = "Shell_7C04A583-9E3E-4f1c-AD65-E05268D0B4D1.efi"
local full = "Shell_EA4BB293-2D7F-4456-A681-1F22F42CD0BC.efi"

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$EDK2"
			# The brotli submodule, from its own archive (as Gentoo).
			for dir in BaseTools/Source/C/BrotliCompress/brotli MdeModulePkg/Library/BrotliCustomDecompressLib/brotli; do
				rmdir "$dir"
				ln -sfT "$PWD/../brotli-$BROTLI" "$dir"
			done
			# And MIPI SyS-T, from its own archive.
			rmdir MdePkg/Library/MipiSysTLib/mipisyst
			ln -sfT "$PWD/../public-mipi-sys-t-$MIPISYST" MdePkg/Library/MipiSysTLib/mipisyst
			test -d MdePkg/Library/MipiSysTLib/mipisyst/library/include
			# As Arch Linux: warnings do not stop the build.
			sed -e 's/ -Werror//g' -i BaseTools/Conf/*.template BaseTools/Source/C/Makefiles/*.makefile
			# Rocky Linux's fix: no MMX or SSE in the shell.
			grep -q 'X64_CC_FLAGS = -mno-mmx -mno-sse' ShellPkg/ShellPkg.dsc ||
				sed -i '/^\[BuildOptions\]/a \  GCC:*_*_X64_CC_FLAGS = -mno-mmx -mno-sse' ShellPkg/ShellPkg.dsc
			grep -q 'X64_CC_FLAGS = -mno-mmx -mno-sse' ShellPkg/ShellPkg.dsc
		]],
			{ EDK2 = src, BROTLI = brotli_version, MIPISYST = mipisyst_commit }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			# (Not $SRC: make takes the environment's variables, and edk2's
			# antlr makefile has its own SRC.)
			cd "$EDK2"
			# The prefix for gcc and objcopy: the system's own.
			export GCC_BIN=""
			make -C BaseTools -j"$(nproc)"
			set +eu
			. ./edksetup.sh
			set -eu
			build -p ShellPkg/ShellPkg.dsc -a X64 -b RELEASE -t GCC -n "$(nproc)"
		]],
			{ EDK2 = src }
		)
	end)
end

function package()
	sh.run(
		[[
		cd "$EDK2"
		out=Build/Shell/RELEASE_GCC/X64
		install -Dm644 "$out/$MINIMAL" "$ROOT/usr/share/edk2-shell/x64/Shell.efi"
		install -Dm644 "$out/$FULL" "$ROOT/usr/share/edk2-shell/x64/Shell_Full.efi"
		install -Dm644 ReadMe.rst Maintainers.txt -t "$ROOT/usr/share/doc/edk2-shell"
	]],
		{ EDK2 = src, MINIMAL = minimal, FULL = full }
	)
	zlicense(src .. "/License.txt")
end

function test()
	-- Both shells are x86-64 UEFI applications (PE, machine 0x8664,
	-- subsystem 10).
	sh.run([[
		for f in "$ROOT"/usr/share/edk2-shell/x64/Shell.efi "$ROOT"/usr/share/edk2-shell/x64/Shell_Full.efi; do
			pe="$(od -An -tu4 -j 60 -N4 "$f" | tr -d ' ')"
			test "$(od -An -tx2 -j "$((pe + 4))" -N2 "$f" | tr -d ' ')" = 8664
			test "$(od -An -tu2 -j "$((pe + 92))" -N2 "$f" | tr -d ' ')" = 10
		done
	]])
	return true
end
