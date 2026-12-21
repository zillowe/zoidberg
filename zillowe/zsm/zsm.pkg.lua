local version = ZOI.VERSION or "1.1.1"
-- The commit the v<version> tag named when this version was packaged:
-- the clone is checked against it (upstream publishes no signed archive).
local commit = "6364ac5732489a10d70c3a5e753ca264bf06d236"

-- local function get_zig_target()
-- 	local os = SYSTEM.OS
-- 	local arch = SYSTEM.ARCH
-- 	if arch == "amd64" then
-- 		arch = "x86_64"
-- 	elseif arch == "arm64" then
-- 		arch = "aarch64"
-- 	end
-- 	return arch .. "-" .. os
-- end

metadata({
	name = "zsm",
	repo = "zillowe",
	version = version,
	revision = "22",
	description = "Modern, security-first replacement for shell-based installation scripts",
	website = "https://zillowe.qzz.io/docs/zds/zsm",
	git = "https://gitlab.com/zillowe/zillwen/zusty/zsm",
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
	license = "Apache-2.0",
	bins = { "zsm" },
	types = { "source" },
	tags = { "zillowe", "cli", "script-manager" },
	platforms = { "linux-amd64" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/zig",
					"zoi:@core/git",
				},
			},
		},
	},
})

function prepare()
	if BUILD_TYPE == "source" then
		-- The tag, which must still point at the commit it named when this
		-- version was packaged.
		cmd(
			[[
			rm -rf source
			git clone -q --depth 1 --branch "v$VER" "$URL" source
			test "$(git -C source rev-parse HEAD)" = "$COMMIT"
		]],
			{ check = true, env = { VER = version, URL = PKG.git, COMMIT = commit } }
		)
		-- cmd("cd " .. BUILD_DIR .. "/source && zig build --release=small -Dtarget=" .. get_zig_target())
	end
end

function build()
	if BUILD_TYPE == "source" then
		cmd("cd source")
		cmd("zig build --release=small -Dtarget=x86_64-linux")
	end
end

function package()
	if BUILD_TYPE == "source" then
		local bin_name = "zsm"
		zcp("source/zig-out/bin/" .. bin_name, "${pkgstore}/bin/" .. bin_name)
	end
end

function uninstall() end

function test()
	cmd(
		[["$BIN/zsm" help | grep -q "ZSM (Zillowe Script Manager)"]],
		{ check = true, env = { BIN = LOCATION.PKGSTORE .. "/bin" } }
	)
	return true
end
