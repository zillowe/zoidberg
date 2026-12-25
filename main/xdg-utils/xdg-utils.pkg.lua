local version = ZOI.VERSION or "1.2.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- GitLab's archive of the v1.2.1 tag (the commit Arch Linux builds),
-- pinned by hash; the hash matches Alpine Linux's APKBUILD and Fedora's
-- sources file (sha512). Upstream publishes no signature.
local sha512 =
	"9b031d9c65247d0bbe0ce11fba10f88e68fa11e8d0fe5d1b09876edd21f59896a4d3be9a23f10afb7436446580b4d38fba99c622767eecec3951be4f5e4aad3e"

-- xdg-open, xdg-mime, xdg-settings and the other desktop integration
-- scripts with their manual pages, as Arch Linux builds them, with the
-- empty /usr/share/desktop-directories Arch Linux adds (so
-- xdg-desktop-menu can install entries). As Arch Linux (which has xmlto,
-- the DocBook style sheets and lynx at build time), the scripts' usage
-- texts, the scripts and their manual pages are regenerated from the
-- DocBook descriptions (xmlto txt renders through lynx) instead of
-- installing the ones committed in the tag. The optional helpers of xdg-screensaver (xset, xprop, Perl's
-- Net::DBus) are not dependencies, as in Arch Linux.

metadata({
	name = "xdg-utils",
	repo = "main",
	version = version,
	revision = "2",
	description = "Command-line tools that assist applications with desktop integration tasks",
	website = "https://www.freedesktop.org/wiki/Software/xdg-utils/",
	git = "https://gitlab.freedesktop.org/xdg/xdg-utils",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The freedesktop.org Portland project",
		website = "https://www.freedesktop.org/wiki/Software/xdg-utils/",
	},
	bins = {
		"xdg-desktop-icon",
		"xdg-desktop-menu",
		"xdg-email",
		"xdg-icon-resource",
		"xdg-mime",
		"xdg-open",
		"xdg-screensaver",
		"xdg-settings",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xdg-open", "xdg-mime" },
		hints = { dnf = "xdg-utils", pacman = "xdg-utils", apt = "xdg-utils" },
	},
	tags = { "shell", "cli", "desktop", "freedesktop" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/xdg/xdg-utils/-/archive/v"
				.. version
				.. "/xdg-utils-v"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/docbook-xsl",
					"zoi:@core/gawk",
					"zoi:@core/libxslt",
					-- xmlto txt renders HTML to text with it
					"zoi:@core/lynx",
					"zoi:@core/make",
					"zoi:@core/xmlto",
				},
			},
		},
	},
	runtime = {
		required = {
			-- xdg-mime's fallback MIME type detection.
			"zoi:@core/file",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/file",
		},
	},
})

local src = "xdg-utils-v" .. version

function build()
	autotools.configure(src, { "--mandir=/usr/share/man" })
	-- The generated scripts, usage texts and manual pages go, so make
	-- regenerates them from desc/*.xml.
	sh.run(
		[[
		make -C "$SRC/scripts" scripts-clean
		rm -f "$SRC"/scripts/xdg-*.txt "$SRC"/scripts/man/xdg-*.1
	]],
		{ SRC = src }
	)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[install -dm755 "$ROOT/usr/share/desktop-directories"]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream has no test suite: the staged scripts run with a scratch
	-- XDG configuration, xdg-mime answers from a test MIME type
	-- association, every manual page is installed and the regenerated
	-- usage texts are in the scripts.
	sh.run([[
		for cmd in xdg-desktop-icon xdg-desktop-menu xdg-email xdg-icon-resource xdg-mime xdg-open xdg-screensaver xdg-settings; do
			test -x "$ROOT/usr/bin/$cmd"
			ls "$ROOT/usr/share/man/man1/$cmd.1"* >/dev/null
			sh -n "$ROOT/usr/bin/$cmd"
		done
		"$ROOT/usr/bin/xdg-open" --version | grep -q "$VER"
		"$ROOT/usr/bin/xdg-mime" --help | grep -qE 'xdg-mime query \{ *filetype'
		"$ROOT/usr/bin/xdg-open" --manual | grep -qi 'opens a file or URL'
		export XDG_CONFIG_HOME="$PWD/xdg-config" XDG_DATA_HOME="$PWD/xdg-data" XDG_CURRENT_DESKTOP=X-Generic
		mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME/applications"
		# xdg-mime only answers with an application whose program exists.
		printf '[Desktop Entry]\nType=Application\nName=Zoi test\nExec=/usr/bin/env\n' \
			> "$XDG_DATA_HOME/applications/zoi-test.desktop"
		printf '[Default Applications]\ntext/plain=zoi-test.desktop\n' > "$XDG_CONFIG_HOME/mimeapps.list"
		test "$("$ROOT/usr/bin/xdg-mime" query default text/plain)" = "zoi-test.desktop"
		test -d "$ROOT/usr/share/desktop-directories"
	]], { VER = version })
	return true
end
