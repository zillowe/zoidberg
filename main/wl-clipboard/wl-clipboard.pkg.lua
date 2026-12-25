local version = ZOI.VERSION or "2.3.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v2.3.0 tag (as Arch Linux builds); the hash
-- matches Fedora's sources file and Alpine Linux's APKBUILD (sha512).
-- Upstream signs nothing.
local sha512 =
	"101dd7a18fbaee0754318cf9ec8403068df4091ccc5d3dd0bd1e46627d56a183c718c206816c08e5dbadf6fd5c747fa0c95eca1925fa27c7eeda133909696f9b"

-- wl-copy and wl-paste: the Wayland clipboard from the command line
-- (through the data-control protocols where the compositor offers them,
-- KWin and Mutter included, else a short-lived surface), as Arch Linux
-- builds them, with their bash, zsh and fish completions. They infer
-- MIME types with xdg-mime (@main/xdg-utils) and /etc/mime.types
-- (@main/mailcap).

metadata({
	name = "wl-clipboard",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Command-line copy/paste utilities for Wayland",
	website = "https://github.com/bugaevc/wl-clipboard",
	git = "https://github.com/bugaevc/wl-clipboard",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sergey Bugaev",
		website = "https://github.com/bugaevc/wl-clipboard",
	},
	bins = { "wl-copy", "wl-paste" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "wl-copy", "wl-paste" },
		hints = { dnf = "wl-clipboard", pacman = "wl-clipboard", apt = "wl-clipboard" },
	},
	tags = { "c", "cli", "wayland", "clipboard" },
	sources = {
		{
			url = "https://github.com/bugaevc/wl-clipboard/archive/v" .. version .. ".tar.gz",
			name = "wl-clipboard-" .. version .. ".tar.gz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/wayland",
		},
		optional = {
			"zoi:@main/xdg-utils:for content type inference in wl-copy",
			"zoi:@main/mailcap:for type inference in wl-paste",
		},
	},
})

local src = "wl-clipboard-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream has no tests, and copying needs a compositor with a focused
	-- seat: the staged programs' version, their Wayland client library,
	-- the error without a display, and the completions and manuals.
	sh.run(
		[[
		B="$ROOT/usr/bin"
		"$B/wl-copy" --version | grep -F "$VER"
		"$B/wl-paste" --version | grep -F "$VER"
		readelf -d "$B/wl-copy" | grep -q 'libwayland-client'
		out="$(env -u WAYLAND_DISPLAY XDG_RUNTIME_DIR="$PWD" "$B/wl-paste" 2>&1 || true)"
		printf '%s\n' "$out" | grep -qi 'wayland'
		test -f "$ROOT/usr/share/bash-completion/completions/wl-copy"
		test -f "$ROOT/usr/share/zsh/site-functions/_wl-copy"
		test -f "$ROOT/usr/share/fish/vendor_completions.d/wl-copy.fish"
		ls "$ROOT"/usr/share/man/man1/wl-clipboard.1* >/dev/null
	]],
		{ VER = version }
	)
	return true
end
