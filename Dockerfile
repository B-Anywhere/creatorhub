FROM python:3.12-slim-bookworm

ENV PYTHONUNBUFFERED=1 PYTHONUTF8=1 PIP_NO_CACHE_DIR=1 \
    PLAYWRIGHT_BROWSERS_PATH=/ms-playwright \
    CREATORHUB_ALLOW_REMOTE=1

RUN apt-get update && apt-get install -y --no-install-recommends \
      nodejs npm patch ca-certificates curl \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY requirements.txt package.json package-lock.json ./
RUN pip install -r requirements.txt \
    && patchright install --with-deps chromium \
    && npm install --no-audit --no-fund \
    && rm -rf /var/lib/apt/lists/*

COPY . .

# Patch chạy lúc build nên không sửa source repo (dễ pull upstream).
# allow-remote.patch: cho phép truy cập qua reverse proxy (Dokploy/Traefik).
# Dịch Trung -> Anh: áp dụng các patch trong patchs/ (lúc build).
# --forward: bỏ qua hunk đã áp dụng; hunk lỗi chỉ cảnh báo, không làm fail build.
RUN set -e; \
    for p in patchs/*.patch; do \
      [ -f "$p" ] || continue; \
      echo "[patch] $p"; \
      patch -p1 --forward --no-backup-if-mismatch -i "$p" || echo "[patch] WARN: một số hunk của $p không áp dụng được"; \
    done; \
    find . -name '*.rej' -delete; \
    [ -f config.yaml ] || cp config.example.yaml config.yaml

EXPOSE 8000
VOLUME ["/app/data", "/app/logs"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=40s \
  CMD curl -fs http://127.0.0.1:8000/ >/dev/null || exit 1

CMD ["python", "-m", "uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--no-access-log", "--proxy-headers", "--forwarded-allow-ips", "*"]
