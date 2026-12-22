local version = ZOI.VERSION or "0.9"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.9 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the git tag signed by Steffen
-- Christgau (55147D9E2AD7D45CC252F1C530462C9368BAB499), which needs a
-- checkout.
local sha512 =
	"245845c8d0f52a18e47411c8adfc5f9ef63a65f2caa04dd76ac033852b3d517000d88202b50be781ff0a4c7da344589dd79cdc1e0a88dbbd1f149d0dfe8db47f"

-- The Web Services Dynamic Discovery daemon, which makes Samba shares show
-- up in Windows' network view and lets gvfs (gvfs-wsdd) and KDE find
-- Windows hosts. Installed as Arch Linux installs it, with Arch's patch
-- (patches/): the units read /etc/conf.d/wsdd, start after smb.service and
-- announce the WORKGROUP workgroup by default. Its firewalld service
-- definitions go to /usr/lib/firewalld/services.
-- As Arch Linux, python-systemd (@main/python/python-systemd) is a
-- dependency: wsdd takes its API socket from systemd's socket activation
-- through it. defusedxml is used when installed (optional).

metadata({
	name = "wsdd",
	repo = "main",
	version = version,
	revision = "2",
	description = "Web Services Dynamic Discovery daemon for Windows discovery and discoverability",
	website = "https://github.com/christgau/wsdd",
	git = "https://github.com/christgau/wsdd",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steffen Christgau",
		website = "https://github.com/christgau",
	},
	bins = { "wsdd" },
	backup = { "${usrroot}/etc/conf.d/wsdd" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "wsdd" },
		hints = { dnf = "wsdd", pacman = "wsdd", apt = "wsdd" },
	},
	tags = { "python", "daemon", "network", "samba", "windows" },
	sources = {
		{
			url = "https://github.com/christgau/wsdd/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "wsdd-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@main/python/python-systemd",
		},
		optional = {
			"zoi:@main/python/defusedxml:to parse network messages with XML bomb protection",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@main/python/python-systemd",
		},
	},
})

local src = "wsdd-" .. version

function prepare()
	once.run("patched", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-Modify-systemd-service-for-Arch.patch"]],
			{ SRC = src }
		)
	end)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		install -D src/wsdd.py "$ROOT/usr/bin/wsdd"
		install -Dm644 AUTHORS README.md -t "$ROOT/usr/share/doc/wsdd"
		install -Dm644 etc/firewalld/services/* -t "$ROOT/usr/lib/firewalld/services"
		install -Dm644 etc/systemd/wsdd.conf "$ROOT/etc/conf.d/wsdd"
		install -Dm644 etc/systemd/*.service etc/systemd/*.socket -t "$ROOT/usr/lib/systemd/system"
		install -Dm644 man/wsdd.8 -t "$ROOT/usr/share/man/man8"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	sh.run(
		[[
		"$ROOT/usr/bin/wsdd" --version | grep -F "$VER"
		grep -q 'EnvironmentFile=-/etc/conf.d/wsdd' "$ROOT/usr/lib/systemd/system/wsdd.service"
		grep -q 'WORKGROUP' "$ROOT/etc/conf.d/wsdd"
		# The socket-activated API socket (through python-systemd).
		ls "$ROOT"/usr/lib/systemd/system/*.socket >/dev/null
		grep -q 'import systemd.daemon' "$ROOT/usr/bin/wsdd"
		ls "$ROOT"/usr/lib/firewalld/services/*.xml >/dev/null
	]],
		{ VER = version }
	)
	return true
end
