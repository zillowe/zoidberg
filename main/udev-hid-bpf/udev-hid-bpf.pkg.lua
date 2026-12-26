local version = ZOI.VERSION or "2.3.0.20260703"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's tag is <release>-<date>; Zoi versions cannot carry a dash.
local tag = version:gsub("%.(%d+)$", "-%1")
-- freedesktop.org GitLab's archive of the tag, as Arch Linux builds it;
-- the hash matches Arch Linux's PKGBUILD (sha256). Upstream signs
-- nothing.
local sha256 = "ad71da0c37a832ae9084e7beb843b90d0718f13cbc5a21efb7a858eedb290eac"

-- udev-hid-bpf loads HID-BPF programs, small kernel fixes for tablets,
-- mice, keyboards and game controllers whose HID descriptors or reports
-- are broken, when udev sees a matching device (the udev rule and hwdb
-- entries it installs). Built as Arch Linux builds it: the loader in Rust
-- (the crates come from Cargo.lock: build() fetches them with cargo fetch
-- --locked, then builds offline; Cargo.lock's own version is set to the
-- tag first, as Arch does), the testing and stable BPF programs compiled
-- with clang against upstream's vmlinux.h, and their hwdb files. Unlike
-- Arch, the rule and hwdb files go to /usr/lib/udev (the vendor
-- directory) instead of upstream's default /etc/udev. Upstream's tests
-- need Python modules that are not packaged (click, GitPython, rich), and
-- Arch ignores their result; test() checks the staged files instead.

metadata({
	name = "udev-hid-bpf",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An automatic HID-BPF loader based on udev events",
	website = "https://gitlab.freedesktop.org/libevdev/udev-hid-bpf",
	git = "https://gitlab.freedesktop.org/libevdev/udev-hid-bpf",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Benjamin Tissoires, Peter Hutterer and the libevdev developers",
		website = "https://gitlab.freedesktop.org/libevdev/udev-hid-bpf",
	},
	bins = { "udev-hid-bpf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "udev-hid-bpf" },
		hints = { dnf = "udev-hid-bpf", pacman = "udev-hid-bpf" },
	},
	tags = { "rust", "bpf", "hid", "udev", "hardware" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/libevdev/udev-hid-bpf/-/archive/"
				.. tag
				.. "/udev-hid-bpf-"
				.. tag
				.. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/elfutils",
					"zoi:@core/gcc",
					"zoi:@core/libbpf",
					-- bpftool
					"zoi:@core/linux-tools:bpf",
					-- clang, for the BPF programs
					"zoi:@core/llvm:clang",
					"zoi:@core/make",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- tools/generate-hwdb.py
					"zoi:@core/python",
					"zoi:@core/rust",
					-- libudev
					"zoi:@core/systemd",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/elfutils:libelf",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/libbpf",
			"zoi:@core/systemd:libs",
			"zoi:@core/zlib",
		},
	},
})

local src = "udev-hid-bpf-" .. tag

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: Cargo.lock's version of the package itself set to
		-- the tag, so --locked accepts it.
		sh.run(
			[[
			cd "$SRC"
			# Upstream's fix (after this release): LLVM 23 leaves large
			# memcpy calls in BPF programs, which have no libc.
			patch -Np1 -i "$PKGLUADIR/patches/0001-raise-the-inline-limit-for-LLVM-23.patch"
			awk -v ver="$TAG" '
				/^name = "udev-hid-bpf"$/ { inpkg = 1; print; next }
				inpkg && /^version = / { print "version = \"" ver "\""; inpkg = 0; next }
				{ print }
			' Cargo.lock > Cargo.lock.new
			mv Cargo.lock.new Cargo.lock
			grep -A1 '^name = "udev-hid-bpf"$' Cargo.lock | grep -qF "version = \"$TAG\""
		]],
			{ SRC = src, TAG = tag }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dbpfs=testing,stable",
			"-Dudevdir=/usr/lib/udev",
			"-Dtests=disabled",
		})
		-- Meson runs cargo with CARGO_HOME=build/cargo-home: the crates are
		-- fetched there, then the build runs offline.
		sh.run(
			[[
			export CARGO_HOME="$PWD/build/cargo-home"
			cargo fetch --locked --manifest-path "$SRC/Cargo.toml" \
				--target "$(rustc -vV | sed -n 's/host: //p')"
			export CARGO_NET_OFFLINE=true
			meson compile -C build
		]],
			{ SRC = src }
		)
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README.md")
end

function test()
	-- The staged loader's version and its BPF program listing, the BPF
	-- objects (ELF, BPF machine), and the udev rule and hwdb files.
	sh.run(
		[[
		U="$ROOT/usr/bin/udev-hid-bpf"
		"$U" --version | grep -F "$TAG"
		n="$(find "$ROOT/usr/lib/firmware/hid/bpf" -name '*.bpf.o' | wc -l)"
		test "$n" -gt 10
		o="$(find "$ROOT/usr/lib/firmware/hid/bpf" -name '*.bpf.o' | head -n 1)"
		readelf -h "$o" | grep -q 'Linux BPF'
		# inspect prints the program's device matches as JSON (the hwdb
		# files are generated from it).
		"$U" inspect "$o" | grep -q '{'
		grep -q '/usr/bin/udev-hid-bpf' "$ROOT/usr/lib/udev/rules.d/81-hid-bpf.rules"
		test -s "$ROOT/usr/lib/udev/hwdb.d/81-hid-bpf-stable.hwdb"
		test -s "$ROOT/usr/lib/udev/hwdb.d/81-hid-bpf-testing.hwdb"
		readelf -d "$U" | grep -q 'libudev'
	]],
		{ TAG = tag }
	)
	return true
end
