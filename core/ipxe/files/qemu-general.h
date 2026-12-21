/*
 * Options of the QEMU network card ROMs (CONFIG=qemu), on top of
 * general.h: Fedora's ROMs have IPv6, HTTPS and NFS, so the extra
 * commands of general.h are left out to keep the ROMs within 256 KiB.
 */
#undef IMAGE_TRUST_CMD
#undef NEIGHBOUR_CMD
#undef NTP_CMD
#undef REBOOT_CMD
#undef PING_CMD
#undef POWEROFF_CMD
#undef CERT_CMD

/*
 * As Fedora (0001-build-customize-configuration.patch): the EFI ROMs are
 * built without HTTPS support, which the UEFI firmware does on its own
 * (and better).
 */
#ifdef PLATFORM_efi
#  undef DOWNLOAD_PROTO_HTTPS
#  undef DOWNLOAD_PROTO_NFS
#  undef SANBOOT_PROTO_AOE
#  undef NET_PROTO_STP
#  undef NET_PROTO_LACP
#  undef NET_PROTO_EAPOL
#  undef NET_PROTO_LLDP
#endif
