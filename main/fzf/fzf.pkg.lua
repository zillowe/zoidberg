local version = ZOI.VERSION or "0.76.0"
local sha512 = "bf857bf4949f6e9c9f999c791cc4ec3a3ac45cb89a8fd7e78ec72524c112b5db02273ccaf53e114d7a3e83f25da2c7609a29ea32965795b0797d6581f2dbc9a8"
-- Upstream publishes no source tarball (only signed git tags, by Junegunn
-- Choi B5FB4AB5F32EC1A0C9DE9637254BC280FEF9C627 and
-- 23F9CCD32FBC4A8D4E822AB8D9770615D226D94C as in Arch Linux's
-- validpgpkeys), so this is GitHub's archive of the tag,
-- pinned by hash.
-- Without git, the Makefile is told the version and the revision (the
-- abbreviated commit of the v0.76.0 tag, which Arch Linux's git checkout
-- reports).
local revision_commit = "96b2a980"

metadata({
	name = "fzf",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Command-line fuzzy finder",
	website = "https://github.com/junegunn/fzf",
	git = "https://github.com/junegunn/fzf",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Junegunn Choi",
		website = "https://github.com/junegunn",
	},
	bins = { "fzf", "fzf-tmux" },
	scope = "system",
	-- Portable: the host provides glibc and the like (their compat tables),
	-- and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "go", "cli", "fuzzy-finder" },
	sources = {
		{
			url = "https://github.com/junegunn/fzf/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "fzf-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/git",
					"zoi:@core/go",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
		},
		optional = {
			"zoi:@core/vim: plugin",
		},
	},
})

-- Where package() stages files: the system root in system scope; in user or
-- project scope the package's store directory (Zoi puts shims in front of
-- the programs there).
local function stage_root()
	if ZOI.scope == "system" then
		return LOCATION.ROOT
	end
	return LOCATION.PKGSTORE
end

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- GOFLAGS are Arch Linux's.
local opts = {
	check = true,
	env = {
		VER = version,
		REV = revision_commit,
		GOFLAGS = "-buildmode=pie -trimpath -mod=readonly -modcacherw",
	},
}

function prepare()
	cmd(
		[[
		# As Arch Linux: link with the system linker (and its LDFLAGS).
		sed -i 's/-w /-w -linkmode external /' "fzf-$VER/Makefile"
	]],
		opts
	)
	-- Fetches the Go modules into the build directory, so that build()
	-- needs no network.
	cmd(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		cd "fzf-$VER"
		go mod download
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOPROXY=off
		export CGO_LDFLAGS="${LDFLAGS:-}"
		export CGO_CFLAGS="${CFLAGS:-}"
		export CGO_CPPFLAGS="${CPPFLAGS:-}"
		export CGO_CXXFLAGS="${CXXFLAGS:-}"
		cd "fzf-$VER"
		make FZF_VERSION="$VER" FZF_REVISION="$REV"
		make FZF_VERSION="$VER" FZF_REVISION="$REV" bin/fzf
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	-- Installed as Arch Linux does: key bindings and completion scripts in
	-- /usr/share/fzf (sourced by the user's shell configuration), the fish
	-- key bindings as a vendor function and the vim plugin in vimfiles.
	cmd(
		[[
		cd "fzf-$VER"
		install -Dm644 man/man1/fzf.1 "$DEST/usr/share/man/man1/fzf.1"
		install -Dm644 man/man1/fzf-tmux.1 "$DEST/usr/share/man/man1/fzf-tmux.1"

		install -dm755 "$DEST/usr/bin"
		install -m755 bin/fzf-tmux "$DEST/usr/bin/"
		install -m755 bin/fzf "$DEST/usr/bin/"

		install -dm755 "$DEST/usr/share/fzf"
		install -m644 shell/*.bash shell/*.zsh "$DEST/usr/share/fzf"
		install -m755 bin/fzf-preview.sh "$DEST/usr/share/fzf/fzf-preview.sh"

		install -Dm644 shell/key-bindings.fish \
			"$DEST/usr/share/fish/vendor_functions.d/fzf_key_bindings.fish"

		install -Dm644 doc/fzf.txt "$DEST/usr/share/vim/vimfiles/doc/fzf.txt"
		install -Dm644 plugin/fzf.vim "$DEST/usr/share/vim/vimfiles/plugin/fzf.vim"
	]],
		opts
	)

	zlicense("fzf-" .. version .. "/LICENSE")
end

function test()
	-- The staged fzf in filter mode (no terminal): a fuzzy query picks the
	-- matching line.
	cmd(
		[=[
		Z="$ROOT/usr/bin/fzf"
		"$Z" --version | grep -qF "$VER"
		test "$(printf 'apple\nzoidberg\nbanana\n' | "$Z" --filter zbg)" = zoidberg
	]=],
		opts
	)
	return true
end
