local version = ZOI.VERSION or "1.1.1"

local function get_go_env()
	local os = SYSTEM.OS
	local arch = SYSTEM.ARCH
	-- The source is not a git checkout here: no VCS stamping, or go build fails.
	return "GOOS=" .. os .. " GOARCH=" .. arch .. " GOFLAGS=-buildvcs=false"
end

metadata({
	name = "lct",
	repo = "zillowe",
	version = version,
	revision = "22",
	description = "Command-line tool for easily adding open-source licenses to your projects",
	website = "https://zillowe.qzz.io/docs/zds/lct",
	git = "https://gitlab.com/zillowe/zillwen/zusty/lct",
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
	bins = { "lct" },
	types = { "source" },
	platforms = { "linux-amd64" },
	tags = { "zillowe", "license", "cli" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/go",
					"zoi:@core/git",
				},
			},
		},
	},
})

function prepare()
	if BUILD_TYPE == "source" then
		cmd("git clone --depth 1 --branch " .. "v" .. version .. " " .. PKG.git .. " source")
	end
end

function build()
	if BUILD_TYPE == "source" then
		cmd("cd source")
		cmd(get_go_env() .. " ./build/build-release.sh")
	end
end

function package()
	if BUILD_TYPE == "source" then
		zcp("source/build/compiled/lct", "${pkgstore}/bin/lct")
	end
end

function uninstall() end

function test()
	cmd([["$BIN/lct" --version]], { check = true, env = { BIN = LOCATION.PKGSTORE .. "/bin" } })
	return true
end
