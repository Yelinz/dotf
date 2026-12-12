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
| Seagate IronWolf Pro 12 TB (ZZ30MX47) | p1 | disk2 | `/mnt/disk2` | 2.7 TB, second mergerfs branch |
| | p7 | data | `/home` | main data disk, ext4 |
| WD 3 TB (WD-WMC5D0D19TC3) | p1 | disk1 | `/mnt/disk1` | old disk, first mergerfs branch |
| WD Elements 1 TB USB | p1 | Elements | `/media/media/Elements` | restic/backrest repo |

Device names (`sda`, `sdb`, ...) change between boots. Always use labels or
UUIDs, and check `lsblk` before running anything destructive.

The 12 TB has two partitions: p1 is the space freed by the old OS partitions
and the RAID half. It sits in front of p7, and ext4 only grows at its end, so
it can't join `/home` without moving the data; it is a pool branch instead.
Being on the same spindle as `/home`, it adds capacity, not redundancy.

## mergerfs pool

```
/mnt/disk1 (3 TB)  ->  /mnt/disk2 (12 TB p1)  ->  /home/media (12 TB p7)  =  /mnt/pool
category.create=ff, minfreespace=100G, moveonenospc=true
```

- New files go to the old 3 TB disk until it has less than 100 GB free, then
  to disk2, and to `/home/media` last, so `/home` stays free for data that
  lives outside the pool (photos, documents, configs). Whole files always live on one
  disk, so losing a disk loses only its files.
- Only media apps use the pool: sonarr, radarr, deluge (`/mnt/pool:/data`),
  copyparty (Downloads, Videos, Musik) and Jellyfin (native, libraries at
  `/mnt/pool/{Musik,Videos/Filme,Videos/Serien}`). Photos (`Bilder`, Immich),
  documents and configs stay on `/home/media` only.
- Hardlinks keep working: downloads (`/data/Downloads`) and libraries
  (`/data/Videos/...`) are in the same container mount, and mergerfs creates
  the link on the branch that holds the source.
- `/mnt/disk1`, `/mnt/disk2` and `/mnt/pool` are `chattr +i` while unmounted, so a disk that
  fails to mount can't silently fill the root fs.
- docker waits for `/mnt/pool` and `/mnt/ssd` (drop-ins in
  `debian/docker.service.d/`, `systemd.services.docker` in `nixos/storage.nix`).

## Files

- `debian/fstab`: storage lines of the current `/etc/fstab`
- `debian/docker.service.d/*.conf`: copy to `/etc/systemd/system/docker.service.d/`
- `debian/smartd.conf`: SMART schedules; the 12 TB is surface-tested in daily
  ~40 min selective spans (full pass every 4 weeks) instead of a 16 h long test
- `debian/smartd-protonmail`: smartd-runner hook that mails warnings via
  Proton SMTP; credentials in `/etc/smartd-mail.env` (not in this repo)
- `nixos/storage.nix`: the layout for the NixOS rebuild (kept in the private parent repo). There
  the 12 TB mounts at `/mnt/data`, with `media` and
  `rclone-vfs-cache` bound back under `/home`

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
