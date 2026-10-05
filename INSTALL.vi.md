# Hướng dẫn cài đặt

Bật **CarPlay không dây gốc của Mazda** trên đầu Mazda Connect chỉ có CarPlay
có dây. Không cần dongle, không thay phần cứng, không nạp firmware.
Đã chạy trên CX-5 2025 (Việt Nam), firmware **74.00.331 4A N**. Firmware
**74.00.333** có các file giống hệt ([`docs/firmware.md`](docs/firmware.md)).

Đỗ xe, nổ máy. **Không làm khi đang lái.** Đọc [`DISCLAIMER.md`](DISCLAIMER.md) trước.

## 1. Chuẩn bị USB (ở nhà)

Cần **hai file tải về**, cả hai đều chép vào USB:

| Tải gì | Ở đâu | Để làm gì |
| --- | --- | --- |
| Bộ kit này | `mzd-wireless-carplay-v1.0.2.zip` ở trang [Releases](https://github.com/dangkhoa116/mzd-wireless-carplay/releases) | các script bật CarPlay không dây |
| Bộ root | [mzd-evo/mzd-connect-1-root](https://github.com/mzd-evo/mzd-connect-1-root) → nút xanh **Code** → **Download ZIP** | các file MP3 mở terminal root trong xe |

Bộ root là dự án riêng, không có giấy phép, nên không được đóng gói kèm ở đây
— hãy tải từ trang của nó.

**Máy tính không có internet?** Tải hai file ZIP bằng máy khác hoặc điện thoại
rồi chép sang. Sau bước này không cần internet nữa — xe không bao giờ kết nối mạng.

### Các bước

1. **Format USB FAT32.** USB lớn hơn 32 GB: dùng [Rufus](https://rufus.ie),
   Boot selection **Non bootable**, File system **Large FAT32**, bấm **START**.
   Sau đó xoá `autorun.inf` và `autorun.ico` Rufus tạo ra.
2. **Giải nén bộ kit này**, chép các file vào **gốc** USB.
3. **Giải nén bộ root.** Nó giải nén ra thư mục `mzd-connect-1-root-main`.
   Mở thư mục đó, chép `css`, `js`, `mp3` và `dev.html` vào **gốc** USB —
   không chép cả thư mục.
4. **Kiểm tra.** USB phải như sau, không có gì nằm trong thư mục phụ:

   ```
   USB (ví dụ D:\)
   ├── css\                ← bộ root
   ├── js\                 ← bộ root (js\run.js)
   ├── mp3\                ← bộ root (a.mp3 ... d.mp3)
   ├── dev.html            ← bộ root
   ├── wcp-enable.sh       ← bộ kit này
   ├── wcp-gate.sh
   ├── wcp-rollback.sh
   ├── cmu-collect.sh
   ├── IN-CAR-STEPS.txt
   ├── INSTALL.txt
   ├── INSTALL-VI.txt
   ├── CREDITS.txt
   └── DISCLAIMER.txt
   ```

   Lý do: các file MP3 gọi `js/run.js` theo đường dẫn cố định ở gốc USB, và
   các lệnh trong hướng dẫn cũng tìm script ở gốc USB.
5. **Không mở rồi lưu file `.sh` bằng Notepad.**
6. **Eject an toàn** trước khi rút.

Hai lỗi hay gặp nhất:

- Chỉ có bộ kit này → xe báo **"No Playable Files"**
- File còn nằm trong `mzd-connect-1-root-main\` hoặc `mzd-wireless-carplay-v1.0.2\`
  → phát nhạc nhưng không hiện menu **^**, hoặc terminal báo `can't open`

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

Cập nhật phần mềm sẽ xoá bản mod và mất quyền root. Muốn có lại CarPlay không
dây: root lại, rồi làm lại hướng dẫn này từ bước 2. Firmware 74.00.333 làm giống
hệt 74.00.331 — xem [`docs/firmware.md`](docs/firmware.md).

## Khi có sự cố

| Hiện tượng | Cách xử lý |
| --- | --- |
| "No Playable Files" khi chọn nguồn USB | Thiếu bộ root: chép `css`, `js`, `mp3`, `dev.html` từ mzd-connect-1-root vào gốc USB. |
| USB phát nhạc nhưng không hiện menu **^** | Bộ root nằm trong thư mục con - chuyển `css`, `js`, `mp3`, `dev.html` ra gốc USB. |
| Màn hình đen sau khi reboot thử | Chờ 5 phút, rồi khởi động lại thật (bước 4). Lần sau tự về có dây. |
| "Unable to Pair Device" / "Invalid Code Entry" sau khi đại lý cập nhật | Bản cập nhật đã xoá danh sách ghép đôi Bluetooth của xe, nhưng iPhone vẫn nhớ xe. Trên iPhone: Cài đặt → Bluetooth → ⓘ → Quên thiết bị này, và Cài đặt → Cài đặt chung → CarPlay → chọn xe → Quên xe này. Xoá iPhone trên xe, rồi ghép đôi lại và xác nhận mã 6 số ở cả hai màn hình. |
| `No writable USB directory found` | `mount -o remount,rw /tmp/mnt/sda1` rồi chạy lại, có ghi đường dẫn. |
| `can't open '/tmp/mnt/sda1wcp-enable.sh'` | Thiếu dấu `/` sau `sda1`. |
| `can't open '/tmp/mnt/sda1/...'` | USB không phải `sda1`. Gõ `ls /tmp/mnt` rồi dùng `sdb1` (hoặc `sd…1` khác) nó hiện ra, ở cả hai chỗ trong lệnh. `sd_nav` là thẻ bản đồ dẫn đường, không phải USB. |
| `currently returns: 2` | Máy đã là phần cứng không dây sẵn, không cần làm gì. |
| Có dòng `!!` | Script đã tự hoàn tác. Không reboot, đọc thông báo. |

---

mzd-wireless-carplay v1.0.2 · © 2026 Đăng Khoa ([@dangkhoa116](https://github.com/dangkhoa116)) · MIT License · https://github.com/dangkhoa116/mzd-wireless-carplay
