local version = ZOI.VERSION or "0.20.0"
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash is the one in the release's
-- SHA256SUMS.
local sha256 = "7def5bbe05e62640f7b030b865b6f304701fd876f7836f5a6a603b56e1f4e30a"

-- Encrypted, deduplicated backups to a disk, over SSH or to a cloud
-- storage, as Arch Linux builds it, with upstream's manual pages and shell
-- completions.

metadata({
	name = "restic",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fast, secure and efficient backup program",
	website = "https://restic.net",
	git = "https://github.com/restic/restic",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alexander Neumann and the restic contributors",
		website = "https://github.com/restic/restic",
	},
	bins = { "restic" },
	scope = "system",
	-- Portable: the host provides glibc (its compat table), and in user or
	-- project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "restic" },
		hints = { dnf = "restic", pacman = "restic", apt = "restic" },
	},
	tags = { "go", "cli", "backup", "encryption" },
	sources = {
		{
			url = "https://github.com/restic/restic/releases/download/v" .. version .. "/restic-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/go",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		optional = {
			"zoi:@core/openssh:for backups to another computer over SSH",
			"zoi:@core/fuse3:for restic mount",
		},
	},
})

-- GOFLAGS are Arch Linux's.
local env = {
	VER = version,
	GOFLAGS = "-buildmode=pie -trimpath -mod=readonly -modcacherw",
}

function prepare()
	-- Fetches the Go modules (verified against go.sum) into the build
	-- directory, so that build() needs no network.
	sh.run(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		cd "restic-$VER"
		go mod download
		go mod verify
	]],
		env
	)
end

function build()
	sh.run(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOPROXY=off
		export CGO_CPPFLAGS="${CPPFLAGS:-}"
		export CGO_CFLAGS="${CFLAGS:-}"
		export CGO_CXXFLAGS="${CXXFLAGS:-}"
		export CGO_LDFLAGS="${LDFLAGS:-}"
		cd "restic-$VER"
		go build \
			-ldflags "-X main.version=$VER -linkmode external -extldflags \"${LDFLAGS:-}\"" \
			-o restic ./cmd/restic
	]],
		env
	)
end

-- Where package() stages files: the system root in system scope; in user or
-- project scope the package's store directory.
local function stage_root()
	if ZOI.scope == "system" then
		return LOCATION.ROOT
	end
	return LOCATION.PKGSTORE
end

function package()
	env.DEST = stage_root()
	sh.run(
		[[
		cd "restic-$VER"
		share="$DEST/usr/share"
		install -Dm755 restic "$DEST/usr/bin/restic"
		install -Dm644 -t "$share/man/man1" doc/man/*.1
		install -Dm644 doc/bash-completion.sh "$share/bash-completion/completions/restic"
		install -Dm644 doc/zsh-completion.zsh "$share/zsh/site-functions/_restic"
		install -Dm644 doc/fish-completion.fish "$share/fish/vendor_completions.d/restic.fish"
	]],
		env
	)
	zlicense("restic-" .. version .. "/LICENSE")
end

function test()
	-- The staged program makes a repository, backs a folder up into it,
	-- checks it and restores the same folder. (Upstream's tests take long
	-- and partly need FUSE.)
	sh.run(
		[[
		r="$ROOT/usr/bin/restic"
		w="$(mktemp -d "$PWD/restic-test.XXXXXX")"
		export RESTIC_REPOSITORY="$w/repo" RESTIC_PASSWORD=zoidberg RESTIC_CACHE_DIR="$w/cache"
		"$r" version | grep -F "restic $VER"
		mkdir "$w/home"
		echo claws > "$w/home/file"
		"$r" init
		(cd "$w" && "$r" backup home)
		"$r" check --read-data
		"$r" restore latest --target "$w/restored"
		diff -r "$w/home" "$w/restored/home"
		! RESTIC_PASSWORD=wrong "$r" snapshots
		rm -rf "$w"
	]],
		env
	)
	return true
end
