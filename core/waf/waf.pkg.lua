local version = ZOI.VERSION or "2.1.9"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, hashed from a download and checked against its
-- signature with gpg. Arch Linux builds the signed git tag.
local sha512 =
	"0bf658d29a57631d5f8dce14df941891321600dc6fa8ff7ddbf56fe6238ace2eb671f672199a7a3530662369e0ae52a426847fb2b1050feb5ccbce43163f3d46"
-- The Waf Project's release key (listed by Arch Linux).
local signing_keys = {
	"8C7EB2F93B0C45F5732FE5D11BAC571DCD772295",
}

-- As Arch Linux builds it: the waf script, rebuilt from waf-light without its
-- bundled copy of waflib, which is installed into Python's site-packages
-- instead (so waf follows the system Python, and a Python upgrade needs a
-- rebuild, as for every Python package). Projects that ship an old waf
-- (JACK2's breaks on current Python) build with this one.

metadata({
	name = "waf",
	repo = "core",
	version = version,
	revision = "1",
	description = "General-purpose build system written in Python",
	website = "https://waf.io/",
	git = "https://gitlab.com/ita1024/waf",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Nagy and the Waf contributors",
		website = "https://waf.io/",
	},
	bins = { "waf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "waf" },
		hints = { dnf = "waf", pacman = "waf", apt = "waf" },
	},
	tags = { "python", "build-system", "development" },
	sources = {
		{
			url = "https://waf.io/waf-" .. version .. ".tar.bz2",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "waf-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			py="$(python3 -c 'import sys; print("%d.%d" % sys.version_info[:2])')"
			# As Arch Linux: waf looks for waflib in site-packages, and the
			# rebuilt script carries no copy of it.
			sed -e "/test(i/ s|dirname|'python$py/site-packages/waf'|" -i waf-light
			python3 ./waf-light configure --prefix=/usr build --make-waf
			sed -i '/^#==>$/,/^#<==$/d' waf
		]],
			{ SRC = src }
		)
	end)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		py="$(python3 -c 'import sys; print("%d.%d" % sys.version_info[:2])')"
		lib="$ROOT/usr/lib/python$py/site-packages/waf/waflib"
		install -Dm755 waf -t "$ROOT/usr/bin"
		install -Dm644 wscript -t "$ROOT/usr/share/waf"
		install -Dm644 waflib/*.py -t "$lib"
		install -Dm644 waflib/Tools/*.py -t "$lib/Tools"
		install -Dm644 waflib/extras/*.py -t "$lib/extras"
		python3 -m compileall -q -d "/usr/lib/python$py" "$ROOT/usr/lib/python$py"
		python3 -O -m compileall -q -d "/usr/lib/python$py" "$ROOT/usr/lib/python$py"
		install -Dm644 README.md -t "$ROOT/usr/share/doc/waf"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The installed script finds the installed waflib, and configures a
	-- project.
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		test -f "$site/waf/waflib/Context.py"
		# The script looks under /usr/lib; WAFDIR points it at the staged copy.
		WAFDIR="$site/waf" "$ROOT/usr/bin/waf" --version | grep -F "$VER"
		dir="$(mktemp -d)"
		printf 'def options(opt):\n\topt.load("compiler_c")\ndef configure(conf):\n\tconf.load("compiler_c")\n' > "$dir/wscript"
		(cd "$dir" && WAFDIR="$site/waf" "$ROOT/usr/bin/waf" configure)
		rm -rf "$dir"
	]],
		{ VER = version }
	)
	return true
end
