local version = ZOI.VERSION or "3.1.7"
local sh = REQUIRE("sh")
-- Upstream's release tarball, checked against its signature (CISOfy's
-- software signing key); the sha512 is also Arch Linux's, Fedora's and
-- Alpine Linux's.
local sha512 =
	"549ae31be7f6e62ad26a3852601bb029c8aba3541375c1627b5dc8e8c342ab6d8ecd03d1f603b11a5d57cfa080500c292518c94ac64a742fd640abc812a78a47"
local signing_key = "84FAA9983B24AEF24D6C87F1FEBB7D1812576482"

-- Lynis, which looks at a system's settings and suggests how to make it
-- safer: "sudo lynis audit system". It changes nothing, and writes its
-- report to /var/log/lynis-report.dat. Shell scripts, installed as Arch
-- Linux does, with a daily lynis.timer that is off until enabled. A patch
-- adds Parlex Linux to the systems it knows. Its checks of packages do not
-- know Zoi; "zoi audit" is for those.

metadata({
	name = "lynis",
	repo = "main",
	version = version,
	revision = "1",
	description = "Security auditing tool for Unix systems",
	website = "https://cisofy.com/lynis/",
	git = "https://github.com/CISOfy/lynis",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Michael Boelen, CISOfy",
		website = "https://cisofy.com/",
	},
	bins = { "lynis" },
	backup = { "${usrroot}/etc/lynis/default.prf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "lynis" },
		hints = { dnf = "lynis", pacman = "lynis", apt = "lynis" },
	},
	tags = { "shell", "security", "audit", "cli" },
	sources = {
		{
			url = "https://downloads.cisofy.com/lynis/lynis-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/coreutils",
			"zoi:@core/findutils",
			"zoi:@core/gawk",
			"zoi:@core/grep",
			"zoi:@core/procps-ng",
			"zoi:@core/sed",
		},
		optional = {
			"zoi:@core/bind: tests of name servers",
			"zoi:@core/iproute2: tests of the network",
			"zoi:@core/nftables: tests of the firewall",
		},
	},
})

local src = "lynis"

function prepare()
	sh.run([[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/0001-parlex.patch"
		sed -i 's|/path/to/lynis|/usr/bin/lynis|' extras/systemd/lynis.service
		# The timer starts it.
		sed -i '/^\[Install\]/,/^WantedBy=/d' extras/systemd/lynis.service
		grep -q '^ExecStart=/usr/bin/lynis ' extras/systemd/lynis.service
	]], { SRC = src })
end

function package()
	sh.run([[
		cd "$SRC"
		install -Dm755 lynis "$ROOT/usr/bin/lynis"
		install -Dm644 default.prf "$ROOT/etc/lynis/default.prf"
		install -d "$ROOT/usr/share/lynis"
		cp -r db include plugins "$ROOT/usr/share/lynis/"
		chmod -R u=rwX,go=rX "$ROOT/usr/share/lynis"
		install -Dm644 -t "$ROOT/usr/share/doc/lynis" README CHANGELOG.md FAQ
		install -Dm644 lynis.8 "$ROOT/usr/share/man/man8/lynis.8"
		install -Dm644 extras/bash_completion.d/lynis "$ROOT/usr/share/bash-completion/completions/lynis"
		install -Dm644 -t "$ROOT/usr/lib/systemd/system" \
			extras/systemd/lynis.service extras/systemd/lynis.timer
	]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- As Fedora: an audit from the source directory, with its report kept
	-- there, here of a few groups of tests.
	sh.run([[
		w="$PWD/lynis-test"
		mkdir -p "$w"
		cd "$SRC"
		sh -n lynis
		for f in include/*; do sh -n "$f"; done
		# As root it asks before it uses files of someone else.
		chown -R "$(id -u):$(id -g)" .
		chmod 644 include/*
		./lynis show version | grep -qxF "$VER"
		./lynis audit system --quick --no-colors --tests-from-group "authentication storage" \
			--logfile "$w/log" --report-file "$w/report" < /dev/null > "$w/out" || { cat "$w/out"; exit 1; }
		grep -q '^hardening_index=' "$w/report"
	]], { SRC = src, VER = version })
	return true
end
