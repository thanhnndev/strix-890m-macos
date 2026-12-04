# strix-890m-macos

**Bắt đầu từ đây nếu bạn muốn chạy AMD Radeon 890M (iGPU Strix Point) trên macOS.** Repo này là cửa vào phần iGPU của dự án
[GA403WM Hackintosh](https://github.com/thanhnndev/ga403wm-hackintosh): driver nào đang chạy, mỗi phần được build từ đâu, và
cách cài, kiểm tra, gỡ, build lại. Bản tiếng Anh đầy đủ: [README.md](README.md), hướng dẫn: [docs/INSTALL.md](docs/INSTALL.md).

> **Đọc trước.**
> - Stack này chỉ chạy trên **một máy**: ASUS ROG Zephyrus G14 **GA403WM** (Ryzen AI 9 HX 370, Radeon 890M, gfx1150),
>   macOS 26 Tahoe build `25G332`. Chưa thử trên GPU hay laptop nào khác.
> - Đây **không phải một kext cài là chạy.** Gồm driver kernel (amdgpu của Linux chạy trong kernel macOS), driver Metal dịch
>   sang Vulkan, driver Vulkan, firmware và nhiều thay đổi hệ thống. Cài cần nhiều bước root và vài lần khởi động lại, và hiện
>   còn giả định những thứ chỉ GA403WM có (xem
>   [What a stranger hits today](docs/INSTALL.md#what-a-stranger-hits-today)).
> - Gần như toàn bộ mã do AI (Claude) viết, chủ máy test trên laptop đó. Lỗi ở đây là kernel panic, màn hình đen hoặc kẹt
>   đăng nhập. Luôn giữ một cách khởi động không có nó.
> - Xây trên driver của [NullMoth Systems](https://nullmothsystems.com), giấy phép PolyForm Noncommercial. Không liên kết hay
>   được NullMoth, AMD, Apple xem xét.

## Repo nào chứa gì

| Bạn cần | Ở đâu |
|---|---|
| Hướng dẫn cài / kiểm tra / gỡ / build | [docs/INSTALL.md](docs/INSTALL.md) (repo này) |
| Mã nguồn driver (`NMXGPU`, `NMXAccel`, `NMXAGDC`), plugin Metal, translator | [thanhnndev/nvidia-macos-driver](https://github.com/thanhnndev/nvidia-macos-driver), fork của driver NullMoth; nhánh ghi trong [bảng stack](README.md#the-stack) |
| EFI OpenCore, script cài, `StrixSbxMap`, `StrixS0ix`, `VCNDec` và phần còn lại của máy | [thanhnndev/ga403wm-hackintosh](https://github.com/thanhnndev/ga403wm-hackintosh) |
| Bản AMD của chính NullMoth (bản test, binary có ký) | [nullmothsystems.com](https://nullmothsystems.com) |
| Lịch sử nghiên cứu (Step01 đến Step72, các kext màn hình khởi động) | [docs/](docs/) và [kexts/](kexts/) trong repo này; không cần cho stack hiện tại |

**Laptop của bạn không phải GA403WM** (890M/880M máy khác, hoặc Krackan 860M / 840M / 820M)? Hãy bắt đầu với bản AMD của
NullMoth. Khác biệt nằm ở [Other GPUs](docs/INSTALL.md#other-gpus).

**Có RTX (GA403WM: RTX 5060)?** Máy chạy driver NVIDIA 3.1 của NullMoth bên dưới stack 890M, cài bằng
`scripts/macos-install-nvidia-3.1.sh` của hub; xem [NVIDIA 3.1 under the 890M stack](docs/INSTALL.md#nvidia-31-under-the-890m-stack).
Đừng bao giờ chạy `uninstall.sh` của NullMoth (nó xoá RADV của stack 890M). App chạy trên 890M mặc định; `NVMTL_GPU=nvidia`
đưa một tiến trình sang RTX.

## Hỏi ở đâu

Mở issue ở [repo này](https://github.com/thanhnndev/strix-890m-macos/issues), ghi model laptop, GPU, `sw_vers`, và kết quả của
[`scripts/verify-igpu.sh`](scripts/verify-igpu.sh). Xoá số serial và dữ liệu cá nhân khỏi log trước khi đăng.

## Giấy phép

Mã viết trong repo này: [Clear BSD](LICENSE). Driver trong fork: **PolyForm Noncommercial 1.0.0**. Mesa: MIT. Firmware amdgpu:
giấy phép firmware của AMD. Xem [NOTICE.md](NOTICE.md).
