# Bài 3: Thiết lập quy trình Build và Push Image lên GHCR

- **Học viên:** `harry-leon`
- **Môn học:** Linux / DevOps
- **Môi trường thực nghiệm:** Docker CLI (`29.8.1`), Git (`2.51.1`), GitHub CLI (`gh`), GitHub Container Registry (`ghcr.io`)

---

## 1. Phân tích yêu cầu đề bài (Requirements Analysis)

### 1.1. Mục tiêu cốt lõi (Objective)
- Hiểu và áp dụng đúng quy tắc đặt tên/tagging của Docker theo chuẩn OCI để liên kết image cục bộ với namespace trên **GitHub Container Registry (`ghcr.io`)**.
- Tạo và phân quyền **Personal Access Token (PAT)** theo nguyên tắc đặc quyền tối thiểu (*Least Privilege*) để xác thực an toàn với registry.
- Khắc phục lỗi xác thực `denied: requested access to the resource is denied` khi `docker push`.

### 1.2. Công cụ & Công nghệ bắt buộc
- `docker` (Docker Engine & Docker CLI)
- Tài khoản GitHub cá nhân (`harry-leon`) và **Classic PAT** có quyền `write:packages` (tự động kèm `read:packages`).
- `git` và `gh` (GitHub CLI) để quản lý mã nguồn và xuất bản repository.

### 1.3. Ràng buộc kỹ thuật & Bảo mật (Security & Constraints)
- **Không dùng mật khẩu chính** của GitHub để đăng nhập Docker CLI.
- **Least Privilege:** PAT chỉ cấp quyền `write:packages` và `read:packages` (thêm `delete:packages` nếu cần dọn dẹp), không cấp toàn quyền `admin` hay `repo` nếu không cần thiết.
- **An toàn thông tin đăng nhập:** Truyền token qua `--password-stdin` thay vì `-p <token>` để tránh lộ token trong `ps aux` hoặc shell history.
- **Chuẩn Namespace GHCR:** `ghcr.io/<OWNER>/<IMAGE_NAME>:<TAG>` (viết thường toàn bộ `<OWNER>` và `<IMAGE_NAME>`).

### 1.4. Tiêu chí kiểm thử (Verification)
- `docker login ghcr.io -u harry-leon --password-stdin` trả về `Login Succeeded`.
- `docker push ghcr.io/harry-leon/payment-service:1.0.0` đẩy thành công các layer lên GHCR.
- Package `payment-service` với tag `1.0.0` hiển thị tại `https://github.com/harry-leon?tab=packages`.

---

## 2. Bối cảnh thực tế (Production Context)
Trong quy trình CI/CD hiện đại, các microservice như `payment-service` cần được đóng gói thành container image và lưu trữ tập trung trên Container Registry (GHCR, ECR, GCR, Docker Hub) để Kubernetes hoặc Docker Compose có thể pull về triển khai. Lỗi `denied: requested access to the resource is denied` là một trong những lỗi phổ biến nhất khi mới cấu hình registry do:
1. Chưa đăng nhập hoặc token hết hạn/thiếu quyền `write:packages`.
2. Tag image sai namespace (ví dụ đẩy `payment-service:1.0.0` thẳng lên Docker Hub thay vì `ghcr.io/<username>/payment-service:1.0.0`).

---

## 3. Phân tích lý thuyết chuyên sâu

### 3.1. Cấu trúc định danh Image chuẩn OCI trên GHCR
Một image reference đầy đủ gồm 4 thành phần:
```text
ghcr.io / harry-leon / payment-service : 1.0.0
└─Registry─┘ └─Namespace─┘ └──Repository──┘ └Tag┘
```
- **Registry:** `ghcr.io` (GitHub Container Registry).
- **Namespace:** Tên người dùng (`harry-leon`) hoặc tên tổ chức (Organization) trên GitHub (bắt buộc viết thường).
- **Repository:** Tên service (`payment-service`).
- **Tag:** Phiên bản (`1.0.0` theo Semantic Versioning).

### 3.2. Cơ chế xác thực PAT & `--password-stdin`
- Khi chạy `docker login ghcr.io -u <user> --password-stdin`, Docker CLI đọc token từ standard input, mã hóa base64 và lưu vào `~/.docker/config.json` (hoặc credential helper của hệ điều hành như `wincred` / `osxkeychain` / `secretservice`).
- Việc dùng `echo $CR_PAT | docker login ... --password-stdin` giúp token không xuất hiện dưới dạng tham số dòng lệnh.

---

## 4. Hướng dẫn thực hành từng bước (Step-by-step Lab)

### Bước 1: Tạo Personal Access Token (PAT) trên GitHub
1. Truy cập **GitHub** → **Settings** → **Developer settings** → **Personal access tokens** → **Tokens (classic)**.
2. Nhấn **Generate new token (classic)**.
3. Đặt tên (ví dụ: `ghcr-payment-service`), chọn thời hạn hợp lý.
4. Tick chọn quyền **`write:packages`** (sẽ tự động chọn `read:packages`).
5. Nhấn **Generate token** và sao chép token (`ghp_...`).

### Bước 2: Đăng nhập GHCR qua Docker CLI
```bash
export CR_PAT=ghp_xxxxxxxxxxxxxxxxxxxx
echo $CR_PAT | docker login ghcr.io -u harry-leon --password-stdin
```

### Bước 3: Build và Tag Image
```bash
docker build -t payment-service:1.0.0 .
docker tag payment-service:1.0.0 ghcr.io/harry-leon/payment-service:1.0.0
```

### Bước 4: Push Image lên GHCR
```bash
docker push ghcr.io/harry-leon/payment-service:1.0.0
```

---

## 5. Mã nguồn Script tự động hóa (`push-ghcr.sh`)

```bash
#!/bin/bash
set -euo pipefail

GITHUB_USER="${GITHUB_USER:-harry-leon}"
IMAGE_NAME="payment-service"
IMAGE_TAG="1.0.0"
REGISTRY="ghcr.io"
FULL_IMAGE="${REGISTRY}/${GITHUB_USER}/${IMAGE_NAME}:${IMAGE_TAG}"

if ! command -v docker >/dev/null 2>&1; then
    echo "Error: docker is not installed or not in PATH." >&2
    exit 1
fi

if [ -z "${CR_PAT:-}" ]; then
    echo "Error: CR_PAT environment variable is not set." >&2
    exit 1
fi

echo "${CR_PAT}" | docker login "${REGISTRY}" -u "${GITHUB_USER}" --password-stdin
docker build -t "${IMAGE_NAME}:${IMAGE_TAG}" .
docker tag "${IMAGE_NAME}:${IMAGE_TAG}" "${FULL_IMAGE}"
docker push "${FULL_IMAGE}"
```

---

## 6. Kết quả kiểm thử & Minh chứng

| Bước kiểm thử | Lệnh thực thi | Kết quả mong đợi |
| :--- | :--- | :--- |
| Build cục bộ | `docker build -t payment-service:1.0.0 .` | Image build thành công, không lỗi |
| Gắn tag GHCR | `docker tag payment-service:1.0.0 ghcr.io/harry-leon/payment-service:1.0.0` | `docker images` hiển thị tag mới |
| Đăng nhập GHCR | `echo $CR_PAT \| docker login ghcr.io -u harry-leon --password-stdin` | `Login Succeeded` |
| Đẩy lên Registry | `docker push ghcr.io/harry-leon/payment-service:1.0.0` | Push thành công, hiển thị digest `sha256:...` |

> **Minh chứng:** Sau khi push, kiểm tra tại `https://github.com/harry-leon?tab=packages` để thấy package `payment-service` phiên bản `1.0.0`.

---

## 7. Góc mở rộng & Câu hỏi phỏng vấn
1. **Tại sao không nên dùng tag `:latest` trong môi trường Production?**
   - `:latest` không bất biến (*mutable*), dễ gây sai lệch phiên bản giữa các node khi scale hoặc rollback. Luôn dùng SemVer (`1.0.0`) hoặc Git commit SHA.
2. **Sự khác biệt giữa Classic PAT và Fine-grained PAT đối với GHCR là gì?**
   - Hiện tại GHCR hỗ trợ đầy đủ **Classic PAT** với scope `write:packages` / `read:packages`.
3. **Làm thế nào để tự động hóa bước này trong GitHub Actions?**
   - Sử dụng biến có sẵn `${{ secrets.GITHUB_TOKEN }}` với quyền `packages: write` trong workflow YAML mà không cần tạo PAT thủ công.
