# Plugin Kéo xe (KTKeoXe) cho Kiếm Thế Offline

Kéo xe cho nhiều tài khoản: acc phụ theo sau chủ party, đánh theo đội trưởng hoặc chỉ đi theo + buff, tự đánh quanh mình, tự ra khỏi hậu doanh Tống Kim, bỏ quái phản đòn... Mở bảng bằng **Alt+K**.

## Cài lần đầu / cập nhật

1. Bấm nút xanh **Code → Download ZIP** trên trang này, giải nén ra một thư mục bất kỳ (ví dụ `D:\CapNhatKeoXe`).
2. Bấm đúp **`CapNhat.bat`**.
3. Lần đầu tool hỏi thư mục **client** của game (thư mục có `Game.exe`, ví dụ `C:\KiemThe_Offline\client`). Tool tự nhớ cho các lần sau.
4. Thoát hẳn game rồi vào lại để nạp bản mới.

Về sau mỗi khi có bản mới chỉ cần bấm đúp lại `CapNhat.bat` (tool tự cập nhật chính nó).

- Tool chỉ ghi vào `client\interface\KTKeoXe` và thêm file còn thiếu trong `client\user\KTKeoXe`.
  Cài đặt từng nhân vật và danh sách `quai_phan_don.txt` bạn đã sửa được **giữ nguyên**.
- Bản cũ được sao lưu trong thư mục `sao_luu` cạnh tool (giữ 3 bản gần nhất).
- Cài lại dù đã mới nhất: `CapNhat.bat -Force`.

## Người giữ repo: đăng bản mới

Sửa plugin trong client của mình, rồi bấm đúp `DangBanMoi.bat`. Tool chép plugin vào repo, tăng số phiên bản (`client\interface\KTKeoXe\version.txt`), commit và đẩy lên GitHub. Cần đăng nhập trước một lần bằng `gh auth login`.
