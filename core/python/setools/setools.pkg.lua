local version = ZOI.VERSION or "4.7.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Fedora's sources file
-- (sha512). Upstream signs nothing.
local sha512 = "105a6f9070e61e392e974bcd5db070f649dd2424747d5c05ce9fc8fb948f4e81cb3c8c61b4e64cafec26d11e140a7b3d31938a89babb6f63dad85256a7adc663"

-- Reads and searches compiled SELinux policies: the Python module semanage
-- and sepolicy use, and seinfo, sesearch, sediff and sechecker. As Fedora's
-- setools-console: without apol (a Qt program), setools-mcp, and sedta and
-- seinfoflow, which need networkx.

metadata({
	name = "setools",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools to analyze SELinux policies",
	website = "https://github.com/SELinuxProject/setools/wiki",
	git = "https://github.com/SELinuxProject/setools",
	license = "GPL-2.0-only AND LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Chris PeBenito and the SETools contributors",
		website = "https://github.com/SELinuxProject/setools",
	},
	bins = { "sechecker", "sediff", "seinfo", "sesearch" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "cli", "security", "selinux" },
	sources = {
		{
			url = "https://github.com/SELinuxProject/setools/archive/" .. version .. ".tar.gz",
			name = "setools-" .. version .. ".tar.gz",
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
					"zoi:@core/libselinux:dev",
					"zoi:@core/libsepol:dev",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cython",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/checkpolicy",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libselinux",
			"zoi:@core/libsepol",
			"zoi:@core/python",
		},
	},
})

local src = "setools-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	sh.run([[
		cd "$ROOT/usr/bin"
		rm apol sedta seinfoflow setools-mcp
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		rm -r "$site/setoolsgui"
		find "$ROOT/usr/share/man" \( -name 'apol.1*' -o -name 'sedta.1*' -o -name 'seinfoflow.1*' \) -delete
		test -s "$ROOT/usr/share/man/man1/sesearch.1"
	]])
	for _, file in ipairs({ "COPYING", "COPYING.GPL", "COPYING.LGPL" }) do
		zlicense(src .. "/" .. file)
	end
end

function test()
	-- One of upstream's policies is compiled, and searched.
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site"
		w="$(mktemp -d)"
		checkpolicy -M -o "$w/policy" "$SRC/tests/library/policyrep/selinuxpolicy.conf"
		"$ROOT/usr/bin/seinfo" "$w/policy" | grep -F 'Statistics for policy file'
		"$ROOT/usr/bin/sesearch" --allow "$w/policy" | grep -F allow
		rm -r "$w"
	]],
		{ SRC = src }
	)
	return true
end
