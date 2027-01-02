set -uo pipefail
mkdir -p out; export HOME=/root
git config --system --add safe.directory '*'
zoi --version
zoi sync --full-history >/tmp/sync.log 2>&1 || tail -20 /tmp/sync.log
# the registry with the changed recipes, for what depends on them
REG=/var/lib/zoi/pkgs/db/zoidberg
for f in opencv weston wildmidi zvbi udisks2 uthash utfcpp squashfuse sstp-client screen strace ostree par2cmdline passt pegtl perl/path-tiny qpdf rust/rustup rust/cargo-nextest rust/wasm-pkg-tools rust/wasm-bindgen libgsf libgphoto2 libmtp libplist libimobiledevice-glue libtatsu librelp libldac libatomic_ops voikko-fi volk vulkan-tools tesseract sdl3_image simde starship zellij lazygit pnpm gnome/libsigc-2.0 libpaper ragel; do
  for x in $(ls main/$f/*.pkg.lua); do install -Dm644 "$x" "$REG/$x"; done
done
rm -f "$REG.db"; zoi --offline sync >/tmp/sync2.log 2>&1 || tail -20 /tmp/sync2.log
echo "overlay done"
bad=
# LibreOffice: signatures, and the recipe's patches against the source
mkdir /tmp/lo; export GNUPGHOME=/tmp/logpg; mkdir -m700 $GNUPGHOME; gpg -q --import main/libreoffice/keys/pgp/*.asc
for n in libreoffice libreoffice-help libreoffice-translations; do f=$n-26.8.4.1.tar.xz; u=https://download.documentfoundation.org/libreoffice/src/26.8.4/$f
  curl -fsSL --retry 3 -o /tmp/lo/$f $u && curl -fsSL -o /tmp/lo/$f.asc $u.asc; h=$(sha256sum < /tmp/lo/$f | cut -d' ' -f1); grep -q "$h" main/libreoffice/libreoffice.pkg.lua && echo "lo hash OK $n" || echo "lo hash BAD $n $h"
  gpg --status-fd 1 --verify /tmp/lo/$f.asc /tmp/lo/$f 2>/dev/null | grep -E 'VALIDSIG|BADSIG|ERRSIG'; done
mkdir /tmp/lo/x; tar xf /tmp/lo/libreoffice-26.8.4.1.tar.xz -C /tmp/lo/x --strip-components=1
for x in main/libreoffice/patches/*.patch; do patch -d /tmp/lo/x -Np1 --dry-run -i "$PWD/$x" >/tmp/e 2>&1 && echo "lo OK $x" || { echo "lo FAIL $x"; head -8 /tmp/e; }; done; rm -rf /tmp/lo; unset GNUPGHOME
# Zen's source against its patches
mkdir /tmp/zen; if curl -fsSL https://github.com/zen-browser/desktop/releases/download/1.28b/zen.source.tar.zst | tee >(sha256sum > /tmp/zen.sum) | zstd -dc | tar x -C /tmp/zen; then sleep 2; cat /tmp/zen.sum
  for x in main/zen-browser/patches/*.patch; do git -C /tmp/zen apply --check "$PWD/$x" 2>/tmp/e && echo "zen OK $x" || { echo "zen FAIL $x"; head -5 /tmp/e; }; done; cat /tmp/zen/browser/config/version.txt; ls /tmp/zen/browser/branding/release | head -3; else echo "zen download failed"; fi; rm -rf /tmp/zen
run() { # HOW PKG
  local how=$1 p=$2 r t0=$SECONDS d; r=$(ls main/$p/*.pkg.lua); d=/tmp/o/$p; mkdir -p "$d"
  local log=out/$(echo "$p" | tr / _).log
  [ -e "main/$p/lua-utils" ] || cp -r lua-utils "main/$p/lua-utils"
  if [ "$how" = pure ]; then set -- --pure --overwrite=/etc/os-release; else set -- --method bwrap --install-deps; fi
  if timeout 3000 zoi package build "$r" "$@" --test --yes -o "$d" </dev/null >"$log" 2>&1; then echo "OK   $p $((SECONDS-t0))s"
  else echo "FAIL $p $((SECONDS-t0))s"; bad="$bad $p"; grep -v 'Included fetch' "$log" | tail -45 | cut -c1-300; fi
  sh scripts/lint-archives.sh "$r" $(find "$d" -name '*.zpa' ! -name '*.debug.zpa') 2>&1 | tail -5
}
inst() { for a in $(find "/tmp/o/$1" -name '*.zpa' ! -name '*.debug.zpa' | sort); do zoi package install "$a" --scope system --yes </dev/null >/tmp/i.log 2>&1 || { echo "install ${a##*/} failed"; tail -8 /tmp/i.log; }; done; }
run pure libplist; inst libplist; run with libimobiledevice-glue; inst libimobiledevice-glue; run with libtatsu
run pure volk; inst volk; run with vulkan-tools
for p in gnome/libsigc-2.0 libpaper ragel tesseract; do run pure $p; done
for p in weston sstp-client ostree zellij simde wildmidi zvbi par2cmdline screen libgsf libgphoto2 librelp udisks2 pegtl qpdf strace; do run pure $p; done
run pure opencv
echo "BAD:$bad"; gzip -9 out/*.log; [ -z "$bad" ]
