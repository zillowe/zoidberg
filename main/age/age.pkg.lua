local version = ZOI.VERSION or "1.4.0"
local sha512 = "0483f0760f39ad1bf67df8dd34e7f231e26ef71e7d9770ea6796cca67417ea174f7d9ac20b24b8178c48b0675a15056f1dd98abc7c9fb560b7f324a8322968d2"
-- Upstream publishes no signature for the source. This is GitHub's archive
-- of the v1.4.0 tag, pinned by hash; the hash matches Arch Linux's PKGBUILD
-- and Alpine Linux's APKBUILD (sha512).

-- Built as Arch Linux builds it: every command (age, age-keygen,
-- age-inspect and the age-plugin-batchpass plugin) with upstream's man
-- pages, and upstream's tests in test().

metadata({
	name = "age",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Simple, modern and secure file encryption tool",
	website = "https://age-encryption.org/",
	git = "https://github.com/FiloSottile/age",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Filippo Valsorda and the age contributors",
		website = "https://github.com/FiloSottile/age",
	},
	bins = { "age", "age-keygen", "age-inspect", "age-plugin-batchpass" },
	scope = "system",
	-- Portable: the host provides glibc (its compat table), and in user or
	-- project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "age", "age-keygen" },
		hints = { dnf = "age", pacman = "age", apt = "age" },
	},
	tags = { "go", "cli", "encryption", "security" },
	sources = {
		{
			url = "https://github.com/FiloSottile/age/archive/v" .. version .. ".tar.gz",
			name = "age-" .. version .. ".tar.gz",
			sha512 = sha512,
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

-- The programs age installs, each with its man page in doc/.
local programs = "age age-keygen age-plugin-batchpass age-inspect"

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- GOFLAGS are Arch Linux's.
local opts = {
	check = true,
	env = {
		VER = version,
		PROGRAMS = programs,
		GOFLAGS = "-buildmode=pie -trimpath -mod=readonly -modcacherw",
	},
}

function prepare()
	-- Fetches the Go modules (verified against go.sum) into the build
	-- directory, so that build() needs no network.
	cmd(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		cd "age-$VER"
		go mod download
		go mod verify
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
		export CGO_CPPFLAGS="${CPPFLAGS:-}"
		export CGO_CFLAGS="${CFLAGS:-}"
		export CGO_CXXFLAGS="${CXXFLAGS:-}"
		export CGO_LDFLAGS="${LDFLAGS:-}"
		cd "age-$VER"
		go build \
			-ldflags "-X main.Version=$VER -linkmode external -extldflags \"${LDFLAGS:-}\"" \
			-o . ./...
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "age-$VER"
		for b in $PROGRAMS; do
			install -Dm755 "$b" "$DEST/usr/bin/$b"
			install -Dm644 "doc/$b.1" "$DEST/usr/share/man/man1/$b.1"
		done
	]],
		opts
	)

	zlicense("age-" .. version .. "/LICENSE")
end

function test()
	-- Upstream's tests, then the staged programs: a key from age-keygen
	-- encrypts a message that decrypts back to itself, and age-inspect
	-- describes the encrypted file.
	cmd(
		[=[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOPROXY=off
		(cd "age-$VER" && go test ./...)

		B="$ROOT/usr/bin"
		T="$(mktemp -d "$PWD/age-test.XXXXXX")"
		"$B/age" --version | grep -qF "$VER"
		"$B/age-keygen" -o "$T/key" 2>/dev/null
		R="$("$B/age-keygen" -y "$T/key")"
		printf 'zoidberg\n' | "$B/age" -r "$R" -o "$T/msg.age"
		test "$("$B/age" -d -i "$T/key" "$T/msg.age")" = zoidberg
		"$B/age-inspect" "$T/msg.age" | grep -q .
		for b in $PROGRAMS; do
			test -x "$B/$b"
			test -s "$ROOT/usr/share/man/man1/$b.1"
		done
		rm -rf "$T"
	]=],
		opts
	)
	return true
end
