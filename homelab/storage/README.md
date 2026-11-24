# Homelab storage

State as of 2026-11-24, after the RAID0 member disk failed and the array was
dissolved.

## Disks

| Disk | Partition | Label | Mount | Role |
|---|---|---|---|---|
| Crucial MX100 512 GB SSD | p1 | ssdswap | swap | only swap on the machine (never on HDD) |
| | p2 | ssd | `/mnt/ssd` | docker data, deluge incomplete, caches |
| | p3 | EFI | `/boot/efi` | boot |
| | p4 | debian-root | `/` | OS |
| Seagate IronWolf Pro 12 TB (ZZ30MX47) | p1 | scratch | `/mnt/scratch` | 2.7 TB spare; same spindle as `/home`, so not a backup target |
| | p7 | data | `/home` | main data disk, ext4 |
| WD 3 TB (WD-WMC5D0D19TC3) | p1 | disk1 | `/mnt/disk1` | old disk, first mergerfs branch |
| WD Elements 1 TB USB | p1 | Elements | `/media/media/Elements` | restic/backrest repo |

Device names (`sda`, `sdb`, ...) change between boots. Always use labels or
UUIDs, and check `lsblk` before running anything destructive.

The 12 TB keeps its two partitions: p1 is the space freed by the old OS
partitions and the RAID half, and it sits in front of p7, so it can't be
merged into `/home` without moving 5 TB.

## mergerfs pool

```
/mnt/disk1 (3 TB, first)  +  /home/media (12 TB, last)  ->  /mnt/pool
category.create=ff, minfreespace=100G, moveonenospc=true
```

- New files go to the old 3 TB disk until it has less than 100 GB free; the
  12 TB is the reliable disk and fills last. Whole files always live on one
  disk, so losing a disk loses only its files.
- Only media apps use the pool: sonarr, radarr, deluge (`/mnt/pool:/data`),
  copyparty (Downloads, Videos, Musik) and Jellyfin (native, libraries at
  `/mnt/pool/{Musik,Videos/Filme,Videos/Serien}`). Photos (`Bilder`, Immich),
  documents and configs stay on `/home/media` only.
- Hardlinks keep working: downloads (`/data/Downloads`) and libraries
  (`/data/Videos/...`) are in the same container mount, and mergerfs creates
  the link on the branch that holds the source.
- `/mnt/disk1` and `/mnt/pool` are `chattr +i` while unmounted, so a disk that
  fails to mount can't silently fill the root fs.
- docker waits for `/mnt/pool` and `/mnt/ssd` (drop-ins in
  `debian/docker.service.d/`, `systemd.services.docker` in `nixos/storage.nix`).

## Files

- `debian/fstab`: storage lines of the current `/etc/fstab`
- `debian/docker.service.d/*.conf`: copy to `/etc/systemd/system/docker.service.d/`
- `nixos/storage.nix`: the same layout as a NixOS module for the planned rebuild

## History

- 2026-11: one RAID0 member (WD 3 TB, `sdd`) failed. ddrescue cloned it to the
  new 12 TB; 6.4 MB were unreadable, all in the old OS partitions (`/`, `/var`,
  `/tmp`), none in `/home`. The only damaged file that mattered was
  `/var/lib/jellyfin/data/jellyfin.db` (one broken index, repaired with no
  data loss).
- The OS moved to the SSD, `/home` was copied off the RAID0 onto 12 TB p7
  (`rsync -aHAXx --no-inc-recursive`: without `--no-inc-recursive`, hardlinks
  between Downloads and Videos are duplicated), then the array was dissolved.
- Open: long SMART self-test on the 12 TB; `fix.py` / `relink-plan.json` in
  `/home/media` can reclaim ~338 GB of downloads that were copied instead of
  hardlinked before.
