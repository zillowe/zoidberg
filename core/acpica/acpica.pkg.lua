local version = ZOI.VERSION or "20260930"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds it; matches
-- Arch's sha512sums. Upstream publishes no signature.
local sha512 =
	"9f6a5982e01f2befa0e150d704a85337036bde115b769bbbabfd781ea4e217973917b4d68765b622d0a2fbbc45acac3e4161693a4a1000f28cf48b74bef7ebd5"

-- The ACPI Component Architecture's tools, as Arch Linux builds them, with
-- Rocky Linux's acpica-tools manual pages (files/; upstream ships none):
-- iasl (the ASL compiler and disassembler, which edk2's build needs),
-- acpidump, acpixtract, acpiexec, acpibin, acpihelp and acpisrc. Rocky's
-- patches are for a 2024 release and upstream since.

metadata({
	name = "acpica",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "ACPI tools: the iasl compiler and disassembler, acpidump, acpixtract and more",
	website = "https://www.intel.com/content/www/us/en/developer/topic-technology/open/acpica/overview.html",
	git = "https://github.com/open-acpica/acpica",
	-- As the tarball's licence files: BSD-3-Clause or GPL-2.0.
	license = "BSD-3-Clause OR GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation and the ACPICA contributors",
		website = "https://github.com/open-acpica/acpica",
	},
	bins = { "acpibin", "acpidump", "acpiexec", "acpihelp", "acpisrc", "acpixtract", "iasl" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "iasl", "acpidump" },
		hints = { dnf = "acpica-tools", pacman = "acpica", apt = "acpica-tools" },
	},
	tags = { "c", "cli", "acpi", "firmware", "hardware" },
	sources = {
		{
			url = "https://github.com/open-acpica/acpica/archive/refs/tags/" .. version .. ".tar.gz",
			name = "acpica-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/flex",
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

local src = "acpica-" .. version

function build()
	once.run("built", function()
		-- As Arch Linux: warnings do not stop the build.
		sh.run([[NOWERROR=TRUE make -C "$SRC" -j"$(nproc)"]], { SRC = src })
	end)
end

function package()
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		for page in "$PKGLUADIR"/files/*.1; do
			install -Dm644 "$page" -t "$ROOT/usr/share/man/man1"
		done
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE.BSD-3-Clause")
	zlicense(src .. "/LICENSE.GPL-2.0-only")
end

function test()
	-- iasl compiles a table and disassembles it back.
	sh.run([[
		dir="$(mktemp -d)"
		cat > "$dir/ssdt.asl" <<'ASL'
DefinitionBlock ("", "SSDT", 2, "PARLEX", "TEST", 1)
{
	Name (TEST, 42)
}
ASL
		"$ROOT/usr/bin/iasl" -p "$dir/ssdt" "$dir/ssdt.asl"
		"$ROOT/usr/bin/iasl" -d "$dir/ssdt.aml"
		grep -q 'TEST, 0x2A' "$dir/ssdt.dsl"
		rm -rf "$dir"
	]])
	return true
end
