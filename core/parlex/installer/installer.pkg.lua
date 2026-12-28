local version = ZOI.VERSION or "2026.12"

-- What makes Zoi's installers (@core/zoi:installer and :installer-gui) the
-- ones of Parlex Linux: files/distro.yaml, with the base packages, the
-- profiles, the groups of applications, the privacy and security options, the
-- boot screens, the drivers and the default answers, and files/screenshots,
-- the pictures of the desktops it names (CREDITS.md there says whose). The
-- installers are the same for every ZoiOS distribution and read it when they
-- start, so a change to it needs neither a release nor a build of Zoi: raise
-- the revision here.
--
-- Not a sub-package of @core/parlex, the package set every installation has:
-- each change would be an update of all of them.

metadata({
	name = "installer",
	repo = "core/parlex",
	version = version,
	revision = "3",
	description = "What the installers offer and install on Parlex Linux",
	website = "https://zillowe.qzz.io/docs/parlex/linux",
	-- The pictures: KDE's and GNOME's.
	license = "Apache-2.0 AND CC-BY-4.0 AND CC-BY-SA-4.0",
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
	-- No zoios = true: the installers also run on other distributions' live
	-- systems, and these are only files.
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "parlex", "distribution", "installer", "configuration" },
})

function prepare()
	-- Only the recipe's own files.
end

function package()
	zcp("${pkgluadir}/files/distro.yaml", "${usrroot}/usr/share/zoios-installer/distro.yaml")
	zcp("${pkgluadir}/files/screenshots", "${usrroot}/usr/share/zoios-installer/screenshots")
	zlicense("${pkgluadir}/files/LICENSE.Apache-2.0", "LICENSE")
end

-- Whether `list` has `item`.
local function has(list, item)
	for _, value in ipairs(list or {}) do
		if value == item then
			return true
		end
	end
	return false
end

-- The names of `items`, in their order.
local function names(items)
	local out = {}
	for _, item in ipairs(items) do
		table.insert(out, item.name)
	end
	return table.concat(out, " ")
end

-- Whether `list` begins with everything in `start`, in the same order.
local function begins_with(list, start)
	for i, item in ipairs(start) do
		if list[i] ~= item then
			return false
		end
	end
	return #list > #start
end

function test()
	cmd(
		[[cmp "$PKGLUADIR/files/distro.yaml" "$ROOT/usr/share/zoios-installer/distro.yaml"]],
		{ check = true }
	)
	cmd([[test -s "$ROOT/usr/share/zoios-installer/screenshots/CREDITS.md"]], { check = true })
	local d = IMPORT("files/distro.yaml")
	assert(d.id == "parlex" and d.name == "Parlex Linux", "it is not Parlex Linux")
	assert(has(d.base_packages, "@core/parlex"), "@core/parlex is not installed")

	-- These four, in the installers and as ISOs.
	assert(names(d.profiles) == "minimal server plasma gnome", "profiles: " .. names(d.profiles))
	local profiles = {}
	for _, profile in ipairs(d.profiles) do
		profiles[profile.name] = profile
	end
	assert(profiles[d.default_profile], "the default profile does not exist")

	for name, p in pairs(profiles) do
		for _, unit in ipairs({ "firewalld.service", "systemd-oomd.service", "fstrim.timer" }) do
			assert(has(p.services, unit), name .. " lacks " .. unit)
		end
		-- It listens on the network.
		assert(not has(p.services, "cups-browsed.service"), name .. " runs cups-browsed")
		-- The desktops' Software Center tells of updates, but not beside this.
		assert(has(p.services, "zoi-update-notice.timer") == not p.desktop, name .. ": update notice")
		if p.desktop then
			-- Its collection brings the firewall.
			assert(has(p.packages, "@main/parlex/desktop:" .. name), name .. " lacks its desktop")
			assert(p.network == "networkmanager", name .. ": network")
			assert(p.bootloader == "limine" and p.boot_menu == "hidden", name .. ": boot menu")
			assert(p.boot_screen == "plymouth" and not p.kernel_params, name .. ": boot screen")
			assert(#p.screenshots > 0, name .. " has no pictures")
			for _, shot in ipairs(p.screenshots) do
				assert(shot.caption ~= "", name .. ": a picture without a caption")
				cmd([[test -s "$ROOT$IMAGE"]], { check = true, env = { IMAGE = shot.image } })
			end
		else
			assert(has(p.packages, "@main/firewalld"), name .. " lacks firewalld")
			assert(not (p.network or p.bootloader or p.boot_menu or p.kernel_params), name .. " is no desktop")
			assert(p.boot_screen == "none", name .. ": boot screen")
		end
	end
	assert(profiles.plasma.desktop == "KDE" and profiles.gnome.desktop == "GNOME", "the desktops")

	-- A server is a minimal system with more.
	local minimal, server = profiles.minimal, profiles.server
	assert(begins_with(server.packages, minimal.packages), "server lacks packages of minimal")
	assert(begins_with(server.services, minimal.services), "server lacks services of minimal")
	for _, unit in ipairs({ "sshd.service", "auditd.service", "fwupd-refresh.timer" }) do
		assert(has(server.services, unit), "server lacks " .. unit)
	end
	-- Its owner turns it on.
	assert(has(server.packages, "@main/tailscale"), "server lacks Tailscale")
	assert(not has(server.services, "tailscaled.service"), "server runs Tailscale")

	-- Only groups whose packages are published.
	assert(names(d.app_groups) == "development containers", "groups: " .. names(d.app_groups))
	for _, choices in ipairs({ d.app_groups, d.hardening }) do
		for _, choice in ipairs(choices) do
			for _, name in ipairs(choice.profiles or {}) do
				assert(profiles[name], choice.name .. " is for a profile that does not exist: " .. name)
			end
		end
	end

	assert(names(d.boot_screens) == "plymouth bootvine none", "boot screens: " .. names(d.boot_screens))
	for _, screen in ipairs(d.boot_screens) do
		-- Only Plymouth's units need `splash`, and start with it.
		assert(has(screen.kernel_params, "splash") == (screen.name == "plymouth"), screen.name .. ": splash")
		assert((screen.name == "none") == not (screen.packages or screen.kernel_params), screen.name .. ": what it adds")
		assert(screen.description ~= "", screen.name .. " says nothing")
	end

	-- SELinux confines programs, unless AppArmor is chosen.
	assert(has(d.features.selinux, "@core/selinux-policy"), "no SELinux")
	assert(has(d.features.apparmor, "@core/apparmor"), "no AppArmor")
	for _, feature in ipairs({ "luks", "btrfs", "grub", "systemd-boot", "limine", "secureboot" }) do
		assert(d.features[feature], "no packages for " .. feature)
	end
	assert(names(d.kernels) == "linux linux-hardened" and d.default_kernel == "linux", "the kernels")
	return true
end
