# Parlex Linux: as Arch Linux (systemd, networkd, /etc/locale.gen, wheel),
# with packages from Zoi.
#
# This file is part of Zoidberg's cloud-init package (it is not part of
# cloud-init upstream). See cloud-init's LICENSE file for license
# information.

import logging

from cloudinit import subp
from cloudinit.distros import PackageList, arch
from cloudinit.settings import PER_ALWAYS, PER_INSTANCE

LOG = logging.getLogger(__name__)


class Distro(arch.Distro):
    """Parlex Linux, whose packages Zoi installs from Zoidberg."""

    def package_command(self, command, args=None, pkgs=None):
        if pkgs is None:
            pkgs = []
        if command == "upgrade":
            cmd = ["zoi", "--yes", "update", "--all"]
        elif command == "remove":
            cmd = ["zoi", "--yes", "uninstall"]
        else:
            cmd = ["zoi", "--yes", "install"]
        if args and isinstance(args, str):
            cmd.append(args)
        elif args and isinstance(args, list):
            cmd.extend(args)
        # A version, when given, as Zoi writes it: name@version.
        for pkg in pkgs:
            if isinstance(pkg, (list, tuple)):
                cmd.append("@".join(str(p) for p in pkg if p))
            else:
                cmd.append(str(pkg))
        subp.subp(cmd, capture=False)

    def update_package_sources(self, *, force=False):
        self._runner.run(
            "update-sources",
            subp.subp,
            [["zoi", "sync"]],
            freq=PER_ALWAYS if force else PER_INSTANCE,
        )

    def install_packages(self, pkglist: PackageList):
        self.update_package_sources()
        self.package_command("install", pkgs=pkglist)
