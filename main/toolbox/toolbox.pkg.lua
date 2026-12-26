local version = ZOI.VERSION or "0.4"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball with the Go modules vendored (released
-- unsigned beside the tag; Arch Linux builds the tag from git). The hash
-- matches Fedora's sources (sha512).
local sha512 =
	"abb98830ad11b45cabd256a52e25c582f5b9b38542b4fc84015a2b1adfa46af2e91fc103e9ded879195f1fee03a83d0cce15f9131d90e1b21c59a4b324a7d67d"

-- Toolbx, interactive development containers on podman that share the
-- user's home, Wayland and X11 sockets, D-Bus, devices and journal (Fedora
-- KDE's default container tool), as Arch Linux builds it: the program
-- (subordinate IDs through shadow's libsubid), its manual pages, the
-- profile.d hook in /etc/profile.d, tmpfiles, completions for Bash, fish and
-- Z shell, and the system tests in /usr/share/toolbox. Containers get the
-- host's CA certificates when p11-kit's server works (checked at build).

metadata({
	name = "toolbox",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tool for interactive command line environments on Linux",
	website = "https://containertoolbx.org/",
	git = "https://github.com/containers/toolbox",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Toolbx contributors",
		website = "https://containertoolbx.org/",
	},
	bins = { "toolbox" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "toolbox" },
		hints = { dnf = "toolbox", pacman = "toolbox", apt = "podman-toolbox" },
	},
	tags = { "go", "containers", "cli", "development" },
	sources = {
		{
			url = "https://github.com/containers/toolbox/releases/download/"
				.. version
				.. "/toolbox-"
				.. version
				.. "-vendored.tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash-completion",
					"zoi:@core/gcc",
					"zoi:@core/go",
					"zoi:@core/meson",
					"zoi:@core/p11-kit",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/shadow",
					"zoi:@core/systemd",
					"zoi:@main/fish",
					"zoi:@main/go-md2man",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/shadow",
			"zoi:@main/containers-common",
			"zoi:@main/flatpak",
			"zoi:@main/podman",
		},
		optional = {
			"zoi:@core/p11-kit: the host's CA certificates inside containers",
			"zoi:@main/fuse-overlayfs: rootless storage where kernel overlayfs fails",
			"zoi:@main/skopeo: lists the images available for toolbox create",
		},
	},
})

local src = "toolbox-" .. version
-- Go's caches stay in the build directory; GOPROXY=off keeps the build on
-- the vendored modules. GOFLAGS are Arch Linux's.
local go_env = {
	GOPATH = "gopath",
	GOPROXY = "off",
	GOFLAGS = "-buildmode=pie -trimpath -mod=vendor -modcacherw",
}

--- Exports Go's environment (with absolute cache paths) before `script`.
--- Without -z now: upstream links lazily (-z lazy), as go-nvml only has its
--- functions where NVIDIA's library is installed. Without -fno-plt too: it
--- makes the program look up every function when it starts, lazy or not.
local function with_go(script)
	return [[
		export GOPATH="$PWD/gopath" GOCACHE="$PWD/gocache" GOPROXY="$GOPROXY" GOFLAGS="$GOFLAGS"
		ldflags="${LDFLAGS:-}"
		cflags="${CFLAGS:-}"
		export CGO_LDFLAGS="${ldflags//-Wl,-z,now/}" CGO_CFLAGS="${cflags//-fno-plt/}" CGO_CPPFLAGS="${CPPFLAGS:-}"
	]] .. script
end

function build()
	once.run("built", function()
		sh.run(with_go([[
			meson setup "$SRC" build \
				--prefix=/usr --libdir=lib --libexecdir=lib --sbindir=bin \
				--buildtype=plain --auto-features=enabled --wrap-mode=nodownload \
				-Db_pie=true -Dprofile_dir=/etc/profile.d
			meson compile -C build -j"$(nproc)"
		]]), { SRC = src, GOPROXY = go_env.GOPROXY, GOFLAGS = go_env.GOFLAGS })
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's unit tests (meson test runs `go test`; the bats system
	-- tests need podman and a session), then the staged program. Its
	-- dynamic linker is below /run/host, which its tmpfiles.d entry makes,
	-- so it is started with the build system's own. It opens libsubid
	-- at run time.
	sh.run(with_go([[
		meson test -C build --print-errorlogs "go vet" "go test"
		# "go fmt" without the vendored modules, which upstream's git lacks.
		unformatted="$(gofmt -l "$SRC/src/cmd" "$SRC/src/pkg" "$SRC"/src/*.go)"
		test -z "$unformatted"
		interp="$(readelf -l "$ROOT/usr/bin/toolbox" | sed -n 's|.*interpreter: /run/host\(/.*\)\]|\1|p')"
		test -x "$interp"
		"$interp" "$ROOT/usr/bin/toolbox" --version | grep -qF "toolbox version $VER"
		grep -qa 'libsubid\.so' "$ROOT/usr/bin/toolbox"
		test -f "$ROOT/etc/profile.d/toolbox.sh"
		test -s "$ROOT/usr/share/man/man1/toolbox.1"
		ls "$ROOT"/usr/share/fish/*/toolbox.fish >/dev/null
		test -f "$ROOT/usr/share/zsh/site-functions/_toolbox"
	]]), { SRC = src, VER = version, GOPROXY = go_env.GOPROXY, GOFLAGS = go_env.GOFLAGS })
	return true
end
