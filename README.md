# Dota 2 Bot — Open Hyper AI (OHA 7.42) | Bản Tối Ưu FPS & Tự Động Chạy FretBots

Đây là bản **Open Hyper AI (OHA 7.42 + FretBots)** độc lập đã được tối ưu hóa hiệu năng CPU/FPS khi chạy **Local Host** và tích hợp cơ chế **tự động bật FretBots** ngay khi vào trận (không cần mở Console gõ lệnh thủ công, không bị Steam Workshop tự động ghi đè).

---

## Điểm nổi bật của bản tối ưu này

- **Tối ưu FPS & giảm giật khung hình (micro-stutter):**
  - **Cache tầng lõi (`global_overrides.lua`):** Cache `GetUnitList` dùng chung cho toàn đội, cache `require()`, `GetScriptDirectory()`, `IsMagicImmune()`, `GetCastRange()`, `GetUnitName()` và tải lười (lazy-load) dữ liệu lưới điều hướng `map_742_navigation.lua` (335 KB).
  - **Giãn nhịp lệch pha thông minh (Staggered Throttling):** Chia lệch nhịp xử lý giữa 10 bot cho `ItemUsageThink`, `AbilityUsageThink` và các hàm `GetDesire()` nặng (`retreat`, `farm`, `outpost`, `roshan`, `rune`, `laning`, `team_roam`, `push`, `defend`), vẫn giữ **phản xạ tức thì (0ms)** khi né đạn bay (`GetIncomingTrackingProjectiles`), duy trì channeling hoặc bị tụt máu đột ngột.
  - **Tắt spam VConsole (`log.lua`):** Chặn hơn 300 lệnh `print` log debug chạy ngầm mỗi giây khi `IsDebug = false`.
- **Tự động kích hoạt FretBots 100%:**
  - Tự chạy `sv_cheats 1` và nạp `FretBots.lua` thông qua `listenserver.cfg` khi tạo phòng **Local Host**.
  - Tự đợi đúng 1 giây sau khi vào màn hình **Chọn Tướng (Hero Selection)** mới bật bảng vote độ khó, tự động bỏ qua chế độ **Demo Hero** và hoàn toàn không ảnh hưởng khi tìm trận Online (Rank / Normal / Turbo).

---

## Hướng dẫn cài đặt

### Bước 1: Mở thư mục cài đặt Dota 2
1. Mở **Steam** → vào **Library** → chuột phải vào **Dota 2** → chọn **Properties** → **Installed Files** → bấm **Browse...**
2. Thư mục `...\Steam\steamapps\common\dota 2 beta` sẽ mở ra.
3. Đi tiếp vào đường dẫn:
   ```text
   game\dota\scripts\vscripts
   ```
   *(Nếu bên trong `vscripts` đang có thư mục hoặc symlink `bots` cũ, hãy đổi tên thành `bots_backup` hoặc xóa đi).*

### Bước 2: Tải mã nguồn vào `vscripts\bots`

- **Cách A — Dùng Git (Khuyên dùng):**
  Mở PowerShell / CMD tại thư mục `game\dota\scripts\vscripts` và chạy:
  ```powershell
  git clone https://github.com/gjndual/Dota2-bot-oha.git bots
  ```
  *(Hoặc chỉ định thẳng đường dẫn đầy đủ)*:
  ```powershell
  git clone https://github.com/gjndual/Dota2-bot-oha.git "<Đường_dẫn_Dota_2>\game\dota\scripts\vscripts\bots"
  ```

- **Cách B — Tải file ZIP từ GitHub:**
  1. Bấm nút **Code → Download ZIP** trên trang GitHub này.
  2. Giải nén toàn bộ nội dung vào thư mục:
     ```text
     <Đường_dẫn_Dota_2>\game\dota\scripts\vscripts\bots
     ```
     *(Sao cho các file như `FretBots.lua`, `bot_generic.lua`, `hero_selection.lua` nằm trực tiếp bên trong thư mục `bots\`).*

### Bước 3: Chạy file cài đặt tự động 1 chạm
1. Mở thư mục:
   ```text
   <Đường_dẫn_Dota_2>\game\dota\scripts\vscripts\bots\Install-to-vscript
   ```
2. Nhấp đúp chạy file **`setup-local-dev.bat`** (không cần quyền Admin).
   - Script này sẽ tự động tạo thư mục cấu hình `game\dota\scripts\vscripts\game\Customize` và cài đặt `game\dota\cfg\listenserver.cfg` + `lan_server.cfg` để FretBots tự khởi động khi vào game.

---

## Hướng dẫn vào chơi trong Dota 2

1. Mở Dota 2 → **Đấu Tập / Tạo Phòng (Create Custom Lobby)** → bấm **Chỉnh sửa (Edit)**:
   - **Chế độ Bot (Radiant / Dire Bots):** Chọn **`Local Dev Script`** *(Script phát triển cục bộ)* cho cả 2 đội, độ khó chọn **Unfair (Không công bằng)**.
   - **Vị trí máy chủ (Server Location):** Chọn **`Local Host`** *(Máy chủ cục bộ)*.
   - **Enable Cheats (Bật gian lận):** Tích chọn **`☑`**.
2. Bấm **OK** → chọn vị trí ngồi của bạn → bấm **Bắt đầu trận đấu (Start Game)**.
3. Ngay khi vào màn hình **Chọn Tướng (Hero Selection)** khoảng 1 giây:
   - Khung chat sẽ tự động hiện dòng chữ xanh: `Welcome to Open Hyper AI (OHA)! FretBots enabled...`
   - Bạn có thể gõ số từ `0` đến `10` vào khung chat để chọn độ khó加成 của FretBots.

> **Lệnh dự phòng thủ công (chỉ dùng nếu bạn không chạy `setup-local-dev.bat`):**
> Mở Console trong màn hình Chọn Tướng và nhập:
> ```text
> sv_cheats 1; script_reload_code bots/fretbots
> ```

---

## Tùy chỉnh cấu hình & tăng thêm FPS cho máy yếu

Bạn có thể chỉnh sửa file cấu hình cá nhân tại:
```text
<Đường_dẫn_Dota_2>\game\dota\scripts\vscripts\game\Customize\general.lua
```
*(Thư mục `game\Customize` này nằm tách riêng ngoài `bots\`, nên khi bạn `git pull` cập nhật code cũng không bị mất cấu hình cá nhân).*

Một số tùy chọn hữu ích trong `general.lua`:
- **`Customize.ThinkLess`**: Mặc định là `1`. Nếu CPU yếu và muốn tăng thêm FPS trong giao tranh tổng, có thể tăng lên `2` hoặc `3`.
- **`Customize.Localization`**: Ngôn ngữ chat của bot (`"en"`, `"zh"`, `"ru"`, `"ja"`).
- **`Customize.Fretbots.Default_Difficulty`**: Độ khó FretBots mặc định (`0` – `10`).
- **`Customize.Fretbots.Allow_To_Vote`**: Đặt `false` nếu muốn áp luôn độ khó mặc định mà không cần hỏi vote đầu trận.
- **`Customize.Ban` / `Customize.Radiant_Heros` / `Customize.Dire_Heros`**: Cấm hoặc chỉ định tướng cho bot.

---

## Gỡ cài đặt

Nếu không muốn dùng nữa:
1. Xóa thư mục `<Đường_dẫn_Dota_2>\game\dota\scripts\vscripts\bots`.
2. Xóa file `<Đường_dẫn_Dota_2>\game\dota\cfg\listenserver.cfg` (và xóa 2 dòng cuối `sv_cheats 1` / `script_reload_code bots/fretbots` trong `cfg\lan_server.cfg` nếu có).
