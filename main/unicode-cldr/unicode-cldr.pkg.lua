local version = ZOI.VERSION or "49.1"
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- The Unicode Consortium's CLDR common data archive, pinned by hash.
-- Unicode does not sign it.
local sha512 =
	"ca7ba22c864c3a19a23ce0830e14c6d84b4ab1bd8295c43db1f4a76da37857cff56e6bb910533797f3ffd405bf228f2df03cf21ac38eb39a9f2d9a167c2bda2d"

-- The Unicode Common Locale Data Repository's common data (XML locale
-- data, supplemental data, the emoji annotations IBus's emoji picker,
-- @main/ibus, names emoji with) in /usr/share/unicode/cldr/common, as Arch
-- Linux installs it, split as Arch Linux splits it (Arch's package names
-- in brackets):
--   main:        everything but the annotations [unicode-cldr]
--   annotations: annotations/ only [unicode-cldr-annotations]

metadata({
	name = "unicode-cldr",
	repo = "main",
	version = version,
	revision = "1",
	description = "Unicode Common Locale Data & Rules",
	website = "https://cldr.unicode.org/",
	license = "Unicode-3.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Unicode Consortium",
		website = "https://cldr.unicode.org/",
	},
	sub_packages = { "main", "annotations" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		annotations = {},
	},
	sub_provides = {
		main = {},
		annotations = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			hints = { pacman = "unicode-cldr" },
		},
		annotations = {
			hints = { dnf = "cldr-emoji-annotation", pacman = "unicode-cldr-annotations" },
		},
	},
	tags = { "data", "unicode", "locale", "i18n" },
	sources = {
		{
			url = "https://unicode.org/Public/cldr/" .. version .. "/cldr-common-" .. version .. ".zip",
			sha512 = sha512,
			extract = "cldr",
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/coreutils",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			-- As Arch Linux.
			main = {
				required = {
					"zoi:@main/unicode-cldr:annotations",
				},
			},
			annotations = {},
		},
	},
})

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[
		install -dm755 "$ROOT/usr/share/unicode/cldr"
		cp -r cldr/common "$ROOT/usr/share/unicode/cldr/"
		chmod -R u=rwX,go=rX "$ROOT/usr/share/unicode/cldr"
	]])
	if sub == "main" then
		files.remove({ "usr/share/unicode/cldr/common/annotations" })
	elseif sub == "annotations" then
		files.keep({ "usr/share/unicode/cldr/common/annotations" })
	end

	zlicense("cldr/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			d="$ROOT/usr/share/unicode/cldr/common"
			test -s "$d/main/en.xml"
			test -s "$d/supplemental/supplementalData.xml"
			test ! -e "$d/annotations"
		]],
		annotations = [[
			grep -q '<annotation cp="😀"' "$ROOT/usr/share/unicode/cldr/common/annotations/en.xml"
		]],
	}
	sh.run(checks[sub])
	return true
end
