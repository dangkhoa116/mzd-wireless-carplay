# Hướng dẫn cài đặt

Bật **CarPlay không dây gốc của Mazda** trên đầu Mazda Connect chỉ có CarPlay
có dây. Không cần dongle, không thay phần cứng, không nạp firmware.
Đã chạy trên CX-5 2025 (Việt Nam), firmware **74.00.331 4A N**.

Đỗ xe, nổ máy. **Không làm khi đang lái.** Đọc [`DISCLAIMER.md`](DISCLAIMER.md) trước.

## 1. Chuẩn bị USB (ở nhà)

1. Format USB **FAT32**. USB lớn hơn 32 GB: dùng [Rufus](https://rufus.ie),
   Boot selection **Non bootable**, File system **Large FAT32**. Xoá
   `autorun.inf` / `autorun.ico` Rufus tạo ra.
2. Giải nén bộ kit vào **gốc** USB (file nằm ngay `D:\`, không trong thư mục con).
3. Tải [mzd-evo/mzd-connect-1-root](https://github.com/mzd-evo/mzd-connect-1-root)
   (nút **Code** → **Download ZIP**), chép `css`, `js`, `mp3`, `dev.html` vào
   **gốc** USB.
4. Không mở rồi lưu file `.sh` bằng Notepad.
5. Eject an toàn.

## 2. Vào terminal root (trong xe)

1. USB một cổng, bàn phím USB cổng kia. **Không dùng hub.** Không cắm iPhone bằng cáp.
2. Chọn nguồn nhạc USB, phát nhạc. Hiện menu **^** → bấm **Open terminal**,
   chờ ~20 giây. Không bấm "Set UI region: EU".
3. Tại dấu `/ #`:
   ```sh
   id              # phải thấy uid=0
   ls /tmp/mnt     # USB là sda1 (nếu thấy sdb1 thì thay sda1 bằng sdb1)
   ```

Lưu ý: bàn phím trong terminal không gõ được `_` và `|`, `Ctrl+C` không dừng
được lệnh — cứ để lệnh chạy xong. Các lệnh dưới đây không cần những phím đó.

## 3. Sao lưu (chỉ đọc)

```sh
sh /tmp/mnt/sda1/cmu-collect.sh --full-backup
```

Mất vài phút. Phải thấy **"verified: archive lists cleanly"** và
**`get_board_type.sh exit code: 1`**. Giữ kỹ thư mục `cmu-collect-…`.

## 4. Biết cách khởi động lại thật

Khi màn hình còn bình thường, thử: tắt máy, mở/đóng cửa, khoá xe, đợi ~10 phút,
nổ máy — phải thấy logo Mazda. Đây là cách cứu nếu lần boot thử bị màn hình đen.

## 5. Bật thử 1 lần boot

```sh
sh /tmp/mnt/sda1/wcp-enable.sh /tmp/mnt/sda1          # chạy thử, đọc PLAN
sh /tmp/mnt/sda1/wcp-enable.sh /tmp/mnt/sda1 --yes    # làm thật
```

Phải kết thúc bằng **DONE** và **Trial boots armed: 1**. Thấy `!!` thì dừng,
không reboot.

```sh
sync
reboot
```

## 6. Thử CarPlay không dây

Chờ tối đa 5 phút. Trên iPhone:

- Cài đặt → Cài đặt chung → CarPlay → quên xe này
- Cài đặt → Bluetooth → quên xe này
- Kết nối lại Bluetooth từ xe
- Đồng ý **"Use Wireless CarPlay?"**

Thử luôn nhạc, gọi điện, bản đồ.

## 7. Kiểm tra lưới an toàn

```sh
reboot
```

Lần này phải về **có dây**. Cắm cáp iPhone, CarPlay có dây phải chạy.

## 8. Giữ vĩnh viễn

Mở lại terminal (bước 2):

```sh
sh /tmp/mnt/sda1/wcp-enable.sh /tmp/mnt/sda1 --yes --permanent
sync
reboot
```

## Gỡ bỏ

```sh
sh /tmp/mnt/sda1/wcp-rollback.sh
```

Chạy lệnh này **trước khi đại lý cập nhật phần mềm**. Giữ USB và thư mục backup.

## Khi có sự cố

| Hiện tượng | Cách xử lý |
| --- | --- |
| "No Playable Files" khi chọn nguồn USB | Thiếu bộ root: chép `css`, `js`, `mp3`, `dev.html` từ mzd-connect-1-root vào gốc USB. |
| USB phát nhạc nhưng không hiện menu **^** | Bộ root nằm trong thư mục con - chuyển `css`, `js`, `mp3`, `dev.html` ra gốc USB. |
| Màn hình đen sau khi reboot thử | Chờ 5 phút, rồi khởi động lại thật (bước 4). Lần sau tự về có dây. |
| `No writable USB directory found` | `mount -o remount,rw /tmp/mnt/sda1` rồi chạy lại, có ghi đường dẫn. |
| `can't open '/tmp/mnt/sda1wcp-enable.sh'` | Thiếu dấu `/` sau `sda1`. |
| `currently returns: 2` | Máy đã là phần cứng không dây sẵn, không cần làm gì. |
| Có dòng `!!` | Script đã tự hoàn tác. Không reboot, đọc thông báo. |

**Không cài AIO tweaks trên firmware 74** — không có firmware để nạp lại.

---

mzd-wireless-carplay v1.0.0 · © 2026 Đăng Khoa ([@dangkhoa116](https://github.com/dangkhoa116)) · MIT License · https://github.com/dangkhoa116/mzd-wireless-carplay
