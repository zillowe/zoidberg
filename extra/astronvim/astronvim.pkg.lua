local version = ZOI.VERSION or "7.1.3"
-- AstroNvim's starter configuration (github.com/AstroNvim/template) at the
-- commit that moved it to AstroNvim v7 ("feat: update template to AstroNvim
-- v7"). The template has no license, so it is not redistributed:
-- astronvim-init downloads this commit for the user and checks it against
-- the hash, as AstroNvim's installation guide clones it. Its lazy.nvim spec
-- tracks AstroNvim `^7`, which the package version follows; update both
-- together when the template moves to a new major version.
local template_commit = "84b6c9957f7aa36611b963f017bc082a6d60e64f"
local template_sha512 = "985b3e01673c97ae8ff60510d658cb0830dca9db014b9561b560e0e7305eccdc315b504a8b0861b80a55ef8051e01d98c8b5a0b6819877fc17a1c6edc51bad17"

metadata({
	name = "astronvim",
	repo = "extra",
	version = version,
	revision = "1",
	description = "Set up AstroNvim, an aesthetic and feature-rich Neovim configuration, with astronvim-init",
	website = "https://astronvim.com",
	git = "https://github.com/AstroNvim/AstroNvim",
	-- The package holds only Zoidberg's astronvim-init script; AstroNvim
	-- itself (GPL-3.0) is installed by Neovim's plugin manager.
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The AstroNvim contributors",
		website = "https://astronvim.com",
	},
	bins = { "astronvim-init" },
	scope = "system",
	-- A shell script, which also installs for one user or a project.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	-- Not ZoiOS-only: a shell script, which runs on other systems too. There,
	-- the host provides its ZoiOS-only dependencies (their compat tables).
	tags = { "neovim", "editor", "config" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/sed",
				},
			},
		},
	},
	runtime = {
		-- astronvim-init downloads and unpacks the template; lazy.nvim
		-- clones AstroNvim and its plugins with git.
		required = {
			"zoi:@core/coreutils",
			"zoi:@core/curl",
			"zoi:@core/git",
			"zoi:@core/tar",
			"zoi:@main/neovim",
		},
		-- What AstroNvim's documentation lists as optional requirements.
		optional = {
			"zoi:@core/tree-sitter:cli: auto-install treesitter parsers",
			"zoi:@main/lazygit: git user interface (<Leader>gg)",
			"zoi:@main/ripgrep: live grep (<Leader>fw)",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { COMMIT = template_commit, SHA512 = template_sha512 },
}

-- Where the program goes: /usr/bin in system scope; in user (or project)
-- scope the package's store directory, which Zoi puts a shim in front of.
local function bin_dir()
	if ZOI.scope == "system" then
		return LOCATION.ROOT .. "/usr/bin"
	end
	return LOCATION.PKGSTORE .. "/bin"
end

function package()
	cmd(
		[[
		sed -e "s/@TEMPLATE_COMMIT@/$COMMIT/" -e "s/@TEMPLATE_SHA512@/$SHA512/" \
			"$PKGLUADIR/files/astronvim-init" > astronvim-init
		install -Dm755 astronvim-init "$BIN/astronvim-init"
	]],
		{ check = true, env = { COMMIT = opts.env.COMMIT, SHA512 = opts.env.SHA512, BIN = bin_dir() } }
	)
	zlicense("${pkgluadir}/files/LICENSE.Apache-2.0", "LICENSE")
end

function test()
	cmd(
		[[
		"$BIN/astronvim-init" --help >/dev/null
		# (`! grep` would not stop a set -e script.)
		if grep -q '@TEMPLATE_' "$BIN/astronvim-init"; then
			echo "astronvim-init still has placeholders" >&2
			exit 1
		fi
		grep -qF "$COMMIT" "$BIN/astronvim-init"
	]],
		{ check = true, env = { BIN = bin_dir(), COMMIT = opts.env.COMMIT } }
	)
	return true
end
