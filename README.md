# JetBackup-PostBackup-MemCleanup

Automatically recovers swap memory after JetBackup 5 completes on cPanel/WHM servers with XFS filesystem.

## ปัญหาที่แก้

JetBackup scan ไฟล์จำนวนมากทุกคืน ทำให้ `xfs_inode` slab cache โตขึ้น kernel swap MariaDB ออก ส่งผลให้เว็บช้าหลัง backup เสร็จ

script นี้รันหลัง backup job สุดท้ายเสร็จอัตโนมัติ:
1. `drop_caches` → reclaim xfs_inode กลับ RAM
2. ตรวจ RAM ว่างพอไหม → `swapoff/swapon` ถ้าพอ
3. MariaDB กลับมาอยู่ใน RAM → เว็บปกติ

## Requirements

- JetBackup 5 (cPanel/WHM)
- AlmaLinux 8/9, CentOS, RHEL
- RAM 64GB+
- XFS filesystem

## ติดตั้ง

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/AnonymousVS/JetBackup-PostBackup-MemCleanup/main/jetbackup-post-cleanup.sh) && chmod 700 /usr/local/sbin/jetbackup-post-cleanup.sh && echo "Install OK"
```

> **หมายเหตุ:** คำสั่งข้างบนรัน script ผ่าน curl โดยตรง ไม่บันทึกไฟล์ชั่วคราว ถ้าต้องการบันทึกใช้คำสั่งนี้แทน:
> ```bash
> curl -fsSL https://raw.githubusercontent.com/AnonymousVS/JetBackup-PostBackup-MemCleanup/main/jetbackup-post-cleanup.sh \
>   -o /usr/local/sbin/jetbackup-post-cleanup.sh && \
> chmod 700 /usr/local/sbin/jetbackup-post-cleanup.sh && \
> chown root:root /usr/local/sbin/jetbackup-post-cleanup.sh && \
> bash -n /usr/local/sbin/jetbackup-post-cleanup.sh && echo "Syntax OK"
> ```

## สร้าง Hook ใน JetBackup

WHM → JetBackup 5 → Hooks → Create New Hook

| Field | ค่า |
|---|---|
| Hook Name | `post-backup-memory-cleanup` |
| Hook Position | `Post` |
| Hook Type | `Backup` |
| Backup Jobs | ว่าง (= ทุก job) |
| Hook Script | `/usr/local/sbin/jetbackup-post-cleanup.sh` |

## ตรวจผล

```bash
tail -30 /var/log/jetbackup-post-cleanup.log && free -h | grep Swap
```

## Logic

```
backup job เสร็จ → hook trigger
  ↓
jetbackup5d processes > 3? → SKIP (รอ job อื่นให้เสร็จก่อน)
  ↓
sleep 60 → sync → drop_caches → sleep 30
  ↓
RAM free >= swap_used + 3GB? → swapoff && swapon ✅
RAM ไม่พอ?                  → SKIP (ปลอดภัย เว็บไม่ล่ม)
```

## ตัวอย่าง log

```
2026-04-17 03:10:00: hook — job=[Daily/jan2026newkey] stage=onBackupEnd
2026-04-17 03:10:00: SKIP — 5 procs running
2026-04-17 03:45:00: hook — job=[Daily/y2026m03sv01] stage=onBackupEnd
2026-04-17 03:45:00: last job done — starting cleanup
2026-04-17 03:46:00: drop_caches done
2026-04-17 03:46:30: swap_used=2048MB free_RAM=45000MB need=5120MB
2026-04-17 03:46:35: swapoff/swapon OK — swap_used=512MB
2026-04-17 03:46:35: cleanup DONE
```

## Note

JetBackup 5 daemon baseline = 3 processes เสมอ:
- `jetbackup5d-main`
- `jetbackup5d-scheduler`
- `jetbackup5d-socketapi`

Hook trigger ทุก job ที่เสร็จ แต่ cleanup จริงเกิดขึ้นเมื่อ processes = 3 เท่านั้น (job สุดท้าย)

## Tested On

- AlmaLinux 9.7 / cPanel WHM / JetBackup 5.3.19 / OVH Singapore
- EPYC 4345P / 128GB RAM / 2,846 domains / OVH S3 destination

## License

MIT
