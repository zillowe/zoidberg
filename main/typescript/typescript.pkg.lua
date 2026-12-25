local version = ZOI.VERSION or "7.1.2"
local sh = REQUIRE("sh")
-- GitHub's archive of the v7.1.2 tag, pinned by hash: the sha256 is the one
-- Homebrew's typescript formula publishes for this archive (it builds the
-- same tag from source). Upstream signs nothing for it; its release assets
-- are prebuilt binaries only. Arch Linux still packages TypeScript 6.
local sha256 = "d6b2903e9ba50144a3d5580bdc9d59e80f0a0534574f4afee94088574b727fca"

-- TypeScript 7, the compiler ported to Go (developed as typescript-go,
-- now in microsoft/TypeScript), built from source with Go: the tsc
-- program, with the standard library declarations (lib.*.d.ts) embedded,
-- and its language server (`tsc --lsp --stdio`; TypeScript 7 has no
-- separate tsserver). The generated Go sources (diagnostics, options, the
-- bundled libraries) are committed upstream, so the build needs neither
-- Node.js nor npm: it is the `go build ./cmd/tsc` that upstream's
-- Herebyfile runs, with CGO off as upstream builds it, the release version
-- stamped as upstream's release flags do, and the libraries embedded (as in
-- the npm packages). The Go modules are fetched in prepare() and checked
-- against go.sum. GNOME Weather and Decibels compile their sources with it.

metadata({
	name = "typescript",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "JavaScript with syntax for types",
	website = "https://www.typescriptlang.org/",
	git = "https://github.com/microsoft/TypeScript",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Microsoft and the TypeScript contributors",
		website = "https://github.com/microsoft/TypeScript",
	},
	bins = { "tsc" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "typescript", pacman = "typescript", apt = "node-typescript" },
	},
	tags = { "go", "typescript", "javascript", "compiler", "lsp" },
	sources = {
		{
			url = "https://github.com/microsoft/TypeScript/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "typescript-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/go",
				},
			},
		},
	},
})

-- GOFLAGS are Arch Linux's for Go programs (PIE, reproducible paths,
-- go.mod and go.sum not rewritten).
local env = {
	VER = version,
	SRC = "TypeScript-" .. version,
	GOFLAGS = "-buildmode=pie -trimpath -mod=readonly -modcacherw",
}

function prepare()
	-- The Go modules of the compiler (tsc/go.mod), verified against go.sum,
	-- into the build directory so that build() needs no network.
	sh.run(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOWORK=off
		cd "$SRC/tsc"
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
		export GOPROXY=off GOWORK=off CGO_ENABLED=0
		cd "$SRC/tsc"
		go build \
			-ldflags "-s -w -X github.com/microsoft/TypeScript/tsc/internal/core.version=$VER" \
			-o ../built/tsc ./cmd/tsc
	]],
		env
	)
end

function package()
	sh.run(
		[[
		install -Dm755 "$SRC/built/tsc" "$ROOT/usr/bin/tsc"
		install -Dm644 -t "$ROOT/usr/share/doc/typescript" "$SRC/README.md" "$SRC/tsc/CHANGES.md"
	]],
		env
	)
	zlicense("TypeScript-" .. version .. "/LICENSE.txt")
	zlicense("TypeScript-" .. version .. "/NOTICE.txt")
end

function test()
	-- The staged compiler reports its version, type-checks (with the
	-- embedded standard library declarations) and compiles a module, and
	-- rejects a type error.
	sh.run(
		[[
		tsc="$ROOT/usr/bin/tsc"
		"$tsc" --version | grep -q "Version $VER"
		mkdir -p ts-test
		printf 'export function add(a: number, b: number): number { return [a, b].reduce((x, y) => x + y, 0); }\n' > ts-test/add.ts
		"$tsc" --strict --target ES2022 --module ES2022 --outDir ts-test/out ts-test/add.ts
		grep -q 'export function add(a, b)' ts-test/out/add.js
		printf 'const x: number = "no";\n' > ts-test/bad.ts
		! "$tsc" --noEmit ts-test/bad.ts
	]],
		env
	)
	return true
end
