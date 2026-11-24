# Homelab storage layout as a NixOS module. Mirrors ../debian/fstab and the
# docker drop-ins; see ../README.md for the reasoning. Not yet deployed:
# the homelab still runs Debian 13. Import from configuration.nix.
{ pkgs, ... }:

let
  pool = "/mnt/pool";
in
{
  environment.systemPackages = [ pkgs.mergerfs pkgs.smartmontools ];

  # 12 TB Seagate: main data disk
  fileSystems."/home" = {
    device = "/dev/disk/by-uuid/55b08aa7-3a2a-4c32-8a5a-39cc80846b1f";
    fsType = "ext4";
    options = [ "noatime" ];
  };
  # 12 TB front partition: second mergerfs branch
  fileSystems."/mnt/disk2" = {
    device = "/dev/disk/by-label/disk2";
    fsType = "ext4";
    options = [ "noatime" "nofail" ];
  };

  # 3 TB WD: first mergerfs branch
  fileSystems."/mnt/disk1" = {
    device = "/dev/disk/by-label/disk1";
    fsType = "ext4";
    options = [ "noatime" "nofail" ];
  };

  # SSD data partition
  fileSystems."/mnt/ssd" = {
    device = "/dev/disk/by-uuid/3b4e4d59-6856-409f-84ae-753bda6152e4";
    fsType = "ext4";
    options = [ "noatime" "nofail" ];
  };
  swapDevices = [
    { device = "/dev/disk/by-uuid/0548fe19-50eb-48b0-b505-60158a6c7408"; priority = 100; options = [ "nofail" ]; }
  ];

  # WD Elements USB backup disk
  boot.supportedFilesystems = [ "ntfs" ];
  fileSystems."/media/media/Elements" = {
    device = "/dev/disk/by-uuid/3262BFF362BFB9C5";
    fsType = "ntfs-3g";
    options = [ "defaults" "nofail" "noatime" "allow_other" "uid=1000" "gid=1000" ];
  };

  # mergerfs media pool: disk1 -> disk2 -> /home/media (ff)
  fileSystems.${pool} = {
    device = "/mnt/disk1:/mnt/disk2:/home/media";
    fsType = "fuse.mergerfs";
    depends = [ "/mnt/disk1" "/mnt/disk2" "/home" ];
    options = [
      "category.create=ff"
      "minfreespace=100G"
      "moveonenospc=true"
      "cache.files=off"
      "dropcacheonclose=true"
      "fsname=pool"
      "nofail"
    ];
  };

  # Containers bind-mount the pool and the SSD; never start them before both
  # are mounted, or they see empty directories and write to the root fs.
  systemd.services.docker.unitConfig.RequiresMountsFor = [ pool "/mnt/ssd" ];

  # One-time, manual (needs the mount points unmounted, so it can't be a
  # tmpfiles rule): make the bare mount points immutable so nothing can land
  # on the root fs if a disk fails to mount.
  #   umount /mnt/pool /mnt/disk1 /mnt/disk2 && chattr +i /mnt/disk1 /mnt/disk2 /mnt/pool && mount -a
}
