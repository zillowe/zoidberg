local version = ZOI.VERSION or "2026.12"

-- Applications for one kind of work each, as package sets. The Parlex
-- Linux installers offer them beside a profile (`app_groups` in the
-- distribution's file), and each can be installed later:
-- `zoi install @main/parlex/apps:graphics`. Sub-packages:
--   graphics:    drawing, photos and vector graphics
--   video:       video editing, recording and streaming, and a player
--   development: the build toolchain, build systems, debuggers and editors
--   containers:  containers, and other distributions inside them
--   virtualization: virtual machines (virt-manager and libvirt with KVM);
--                they need `zoi service enable libvirt`
-- Nothing here is in the desktops' own sets (@main/parlex/desktop), but
-- Git and Toolbx, which the other profiles lack.

metadata({
	name = "apps",
	repo = "main/parlex",
	version = version,
	revision = "1",
	description = "Sets of applications for Parlex Linux, by kind of work",
	website = "https://zillowe.qzz.io/docs/parlex/linux",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	type = "collection",
	types = { "source" },
	zoios = true,
	sub_packages = { "graphics", "video", "development", "containers", "virtualization" },
	main_subs = { "graphics", "video", "development", "containers", "virtualization" },
	tags = { "meta", "parlex", "distribution", "applications" },
})

dependencies({
	runtime = {
		sub_packages = {
			graphics = {
				required = {
					"zoi:@main/gimp",
					"zoi:@main/kde/krita",
					"zoi:@main/inkscape",
					"zoi:@main/kde/digikam",
				},
			},
			video = {
				required = {
					"zoi:@main/kde/kdenlive",
					"zoi:@main/obs-studio",
					"zoi:@main/vlc",
				},
			},
			development = {
				required = {
					"zoi:@core/base:dev",
					"zoi:@core/cmake",
					"zoi:@core/gdb",
					"zoi:@core/git",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/nodejs",
					"zoi:@core/python",
					"zoi:@core/valgrind",
					"zoi:@main/neovim",
					"zoi:@main/ripgrep",
					"zoi:@main/strace",
				},
			},
			containers = {
				required = {
					"zoi:@main/distrobox",
					"zoi:@main/podman",
					"zoi:@main/skopeo",
					"zoi:@main/toolbox",
				},
			},
			virtualization = {
				required = {
					"zoi:@main/libvirt",
					"zoi:@main/virt-manager",
				},
			},
		},
	},
})

function prepare()
	-- Meta-package / collection definition
end

function package()
	-- The sets: their dependencies are the content.
end
