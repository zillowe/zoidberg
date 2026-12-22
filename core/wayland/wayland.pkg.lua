local version = ZOI.VERSION or "1.26.0"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's sha512sums (Arch Linux pins the same tarball by
-- sha256); the release is also checked against its signature.
local sha512 =
	"50861b0c40cedec5f31b49ff1e99fc135a299fa4a8e2ff50ff4bac3f42e2f3f7be38271929fd2f6e58d83d5df516f643946ceba7937cc199581487c082c7ec31"
-- Simon Ser, who signed this release (one of the keys Arch Linux lists); the
-- committed key is keys.openpgp.org's copy, whose bindings are current.
local signing_keys = {
	"34FF9526CFEF0E97A340E2E40FDE7BE0E88F5E48",
}

-- As Arch Linux builds it: the client, server, cursor and EGL libraries and
-- wayland-scanner. Differences: the documentation (Arch's wayland-docs, built
-- with Doxygen, Graphviz, xmlto and mdbook) is not built, as Alpine Linux does
-- not either: mdbook (@main/rust/mdbook) is packaged, but Graphviz's dot is
-- required and @main/graphviz builds with Qt 6 (gvedit), which needs
-- Wayland, a build cycle. As Arch Linux, it depends on @main/default-cursors (the
-- "default" cursor theme libwayland-cursor loads).

metadata({
	name = "wayland",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A computer display server protocol",
	website = "https://wayland.freedesktop.org/",
	git = "https://gitlab.freedesktop.org/wayland/wayland",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kristian Høgsberg and the Wayland contributors",
		website = "https://wayland.freedesktop.org/",
	},
	bins = { "wayland-scanner" },
	provides = {
		"libwayland-client.so",
		"libwayland-cursor.so",
		"libwayland-egl.so",
		"libwayland-server.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = {
			"libwayland-client.so.0",
			"libwayland-cursor.so.0",
			"libwayland-egl.so.1",
			"libwayland-server.so.0",
		},
		hints = { dnf = "libwayland-client", pacman = "wayland" },
	},
	tags = { "c", "library", "wayland", "display" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/wayland/wayland/-/releases/"
				.. version
				.. "/downloads/wayland-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/libffi",
					-- wayland-scanner validates protocols against the DTD.
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/expat",
			"zoi:@core/glibc",
			"zoi:@core/libffi",
			"zoi:@core/libxml2",
			"zoi:@main/default-cursors",
		},
	},
})

local src = "wayland-" .. version

function build()
	meson.setup(src, "build", { "-Ddocumentation=false" })
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged scanner
	-- generates a client header from the staged core protocol.
	sh.run(
		[[
		# Directly in /tmp: a socket's path has to fit in 108 bytes.
		w="$(mktemp -d /tmp/wl.XXXXXX)"
		XDG_RUNTIME_DIR="$w" meson test -C build --print-errorlogs
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		test "$("$ROOT/usr/bin/wayland-scanner" --version 2>&1)" = "wayland-scanner $VER"
		"$ROOT/usr/bin/wayland-scanner" client-header "$ROOT/usr/share/wayland/wayland.xml" "$w/c.h"
		grep -q 'wl_display_get_registry' "$w/c.h"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" \
			wayland-client wayland-server wayland-cursor wayland-egl wayland-scanner
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
