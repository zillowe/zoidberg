local repo_owner = "zillowe"
local repo_name = "hello"
local version = ZOI.VERSION or "5.0.0"
-- The commit the v<version> tag named when this version was packaged:
-- the clone is checked against it (upstream publishes no signed archive).
local commit = "2218bf8cbcc15528bf0a5482f391725e3e76e622"
local git_url = "https://github.com/" .. repo_owner .. "/" .. repo_name .. ".git"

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
	name = "hello",
	repo = "zillowe",
	version = version,
	revision = "22",
	description = "Hello World",
	website = "https://github.com/zillowe/hello",
	git = git_url,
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
	bins = { "hello" },
	types = { "source" },
	platforms = { "linux-amd64" },
	tags = { "zillowe", "example", "hello", "cli" },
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
		local bin_name = "hello"
		zcp("source/zig-out/bin/" .. bin_name, "${pkgstore}/bin/" .. bin_name)
	end
end

function uninstall() end

function test()
	-- The greeting goes to stderr.
	cmd(
		[["$BIN/hello" 2>&1 | grep -qx "Hello, World!"]],
		{ check = true, env = { BIN = LOCATION.PKGSTORE .. "/bin" } }
	)
	return true
end
