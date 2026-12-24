local version = ZOI.VERSION or "3.3"
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag (upstream publishes no tarball of
-- its own, nor a signature). The hash is Alpine Linux's (mbrola 3.3
-- APKBUILD sha512sums, same URL).
local sha512 =
	"4c15481d2afc7f459c511d2f2791ae1f0f89893ea86fcde113c73f9b5509b893bc7beac8ec5fa76ca0f4e0aca35982ff1db15e8611514d91991608aee004c3f2"

-- The MBROLA synthesis engine only, as Alpine Linux packages it (Arch Linux
-- has it in the AUR only). eSpeak NG drives it for its mb-* voices. The
-- MBROLA voices (diphone databases) are not packaged: their licence
-- forbids commercial use and modification, so they are not Free Software
-- and cannot go into core; users install the ones they need themselves
-- into /usr/share/mbrola.

metadata({
	name = "mbrola",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Speech synthesizer based on the concatenation of diphones",
	website = "https://github.com/numediart/MBROLA",
	git = "https://github.com/numediart/MBROLA",
	license = "AGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thierry Dutoit and the TCTS Lab of the Faculté Polytechnique de Mons",
		website = "https://github.com/numediart/MBROLA",
	},
	bins = { "mbrola" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "mbrola" },
		hints = { dnf = "mbrola" },
	},
	tags = { "c", "cli", "speech", "accessibility" },
	sources = {
		{
			url = "https://github.com/numediart/MBROLA/archive/refs/tags/" .. version .. "/mbrola-" .. version .. ".tar.gz",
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
		},
	},
})

local src = "MBROLA-" .. version

function build()
	-- Upstream's Makefile appends its own flags to the distribution's
	-- CFLAGS; CC is overridden because its `gcc -ansi -pedantic` rejects
	-- current glibc headers (Alpine Linux drops it with a patch); unistd.h
	-- declares the swab() it uses.
	sh.run([[make -C "$SRC" CC="gcc -include unistd.h -D_GNU_SOURCE"]], { SRC = src })
end

function package()
	sh.run([[install -Dm755 "$SRC/Bin/mbrola" -t "$ROOT/usr/bin"]], { SRC = src })
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream's tests need voices and an external script (Alpine Linux
	-- does not run them either): what the staged program
	-- prints without arguments. (It reports
	-- the engine's internal version, 3.02b, not the release's.)
	sh.run([[
		out="$("$ROOT/usr/bin/mbrola" 2>&1 || true)"
		printf '%s\n' "$out" | grep -q 'speech synthesizer'
	]])
	return true
end
