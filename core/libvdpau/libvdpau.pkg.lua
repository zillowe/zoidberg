local version = ZOI.VERSION or "1.5"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the 1.5 tag, pinned by hash; it matches Alpine
-- Linux's APKBUILD (sha512). Upstream publishes no signature (Arch Linux
-- builds the git tag).
local sha512 =
	"cebe0e0d9411b87238fa2adec40516881c61a67f33f80c22372f514e672e2dff839687291ab0b01d47af811c254fa65da579f360fcded3f65e382720548d3ea5"

-- As Arch Linux: libvdpau (the VDPAU wrapper that loads a driver from
-- /usr/lib/vdpau) with DRI2 driver discovery, and the vdpau_trace module.
-- Also the Doxygen API documentation (with Graphviz's diagrams), in the
-- docs sub-package as Fedora's libvdpau-docs (Arch Linux's build has no
-- doxygen, so meson's auto option leaves it out there). Mesa no
-- longer ships VDPAU drivers; NVIDIA's driver and libvdpau-va-gl are not
-- in Zoidberg, so this is for programs (ffmpeg) that link libvdpau.

metadata({
	name = "libvdpau",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Nvidia VDPAU library",
	website = "https://www.freedesktop.org/wiki/Software/VDPAU/",
	git = "https://gitlab.freedesktop.org/vdpau/libvdpau",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "NVIDIA Corporation",
		website = "https://gitlab.freedesktop.org/vdpau/libvdpau",
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		docs = {},
	},
	sub_provides = {
		main = { "libvdpau.so" },
		docs = {},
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
			libs = { "libvdpau.so.1" },
			hints = { dnf = "libvdpau", pacman = "libvdpau", apt = "libvdpau1" },
		},
	},
	tags = { "c", "library", "video", "vdpau", "hardware-acceleration" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/vdpau/libvdpau/-/archive/" .. version .. "/libvdpau-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/xorgproto",
					"zoi:@main/graphviz",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxext",
				},
			},
			docs = {},
		},
	},
})

local src = "libvdpau-" .. version

local doc_files = { "usr/share/doc/libvdpau" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddri2=true", "-Ddocumentation=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(doc_files)
	elseif sub == "docs" then
		files.keep(doc_files)
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[
			test -s "$ROOT/usr/share/doc/libvdpau/html/index.html"
			# Graphviz's include graphs (and their legend).
			find "$ROOT/usr/share/doc/libvdpau/html" -name '*__incl.*' -o -name 'graph_legend*' | grep -q .
		]])
		return true
	end
	-- Upstream's tests (as Arch Linux's check()), then the staged files.
	sh.run(
		[[
		meson test -C build --print-errorlogs
		test -e "$ROOT/usr/lib/libvdpau.so.1"
		test -e "$ROOT/usr/lib/vdpau/libvdpau_trace.so.1"
		test -f "$ROOT/etc/vdpau_wrapper.cfg"
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion vdpau)" = "$VER"
	]],
		{ VER = version }
	)
	return true
end
