#!/usr/bin/env bash
set -e

PASS="$1"
if [ -z "$PASS" ]; then
    echo "❌ Password required! Usage:"
    echo "   !curl -sL https://raw.githubusercontent.com/hatpeti/colbconnect/main/run.sh | bash -s YOUR_PASS"
    exit 1
fi

ENC_BLOB="ESE4wQAn5kSQZDzM5Dy5j4tW/CwR2zKjr27ZEHNNVQJ358MfywQCuKeDQ7r4ecyiVnwI9XkZNRFdS6mqqfrOW2ngG6LP1ei08JJXDGuWQfviVU5xE+w8cmX4PeUExK8PQchZ+TRT5N5QArvtjcMncWEbYk+xHaAN+42FUIyVKR7/DfsLXqEZGkOd1EhUgyKEHefPfEwEV4H+XDuN433t5p/EcAbaywHTURNq0DGo5JGWE71gCEvyjQGnFA9n9pSEV7HKCuTdtHWr6ntwmNcYNK6nozZ30C8nQKc//nsZF09lwozpBKHzogdMupCZoFfFOyCM2nsXqzjQhFB2Vid2TxqKzbahvUoaz9c9Ueg2XDJOqptABm74swTLyV7Wj8JgPM20sah9KLbYvq9FVjrJoFk8y3VwILZdyIFxKHU73PNXTXrqPPOdUTAvZzWn3hhRs51HW8VgH/tYoNpjvnf1TGph19dAqT6enSbAcWeZphGIyRWDFb7VudeWFZq5A5auLM55QKW1Lb2APfhFy7B2p+W5Nm323wgxNnpIfaix9OnHcsGaVzTD0RFU9SOJLYZ6qxtVHTR1LRZ6RcrbGG9meDCnPrYzhBlAxcr3C6prv7KykCqeRfTYyzyNOZT7H4gosYZy+7hPFfdIz/qyuSSST55xS3XARzFHR+77a8AetWqjgQBEO7oaDxefhLwIXtYa4xAqzMHk/FRu7Q+uRffGxc3Jj+kWF2tIwmuQVtQUotKip8t3V58R3m/Zq01611gJvXzATGentcuw8KVU7/b9VBCZPmGep018ue5wM8aryaRImDzSjDUjeB6hXHYqCYICpjJS3zaaSg=="

# Ensure cryptography is available for AES-256-GCM decryption
python3 -c "import cryptography" 2>/dev/null || pip install -q cryptography

echo "🔐 Verifying password..."
BOT_CONFIG=$(ENC_BLOB="$ENC_BLOB" RUN_PASS="$PASS" python3 - <<'PYEOF'
import os, sys, base64, hashlib, json
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

raw = base64.b64decode(os.environ["ENC_BLOB"])
salt, nonce, ct = raw[:16], raw[16:28], raw[28:]
key = hashlib.pbkdf2_hmac("sha256", os.environ["RUN_PASS"].encode("utf-8"), salt, 600000, dklen=32)
try:
    pt = AESGCM(key).decrypt(nonce, ct, None)
    json.loads(pt.decode("utf-8"))
except Exception:
    sys.exit(2)
print(base64.b64encode(pt).decode("ascii"), end="")
PYEOF
) || { echo "❌ Invalid password! Access denied."; exit 1; }
unset PASS ENC_BLOB
echo "✅ Authorized! Starting setup..."

# Stop any leftover worker.py in this Colab runtime to prevent duplicate messages / AUTH_KEY_DUPLICATED
pkill -f "python.*worker\.py" 2>/dev/null || true
sleep 1

# 1. FFmpeg 7 (Ultra-fast NVENC + Subtitle Rendering)
if ! ffmpeg -version 2>/dev/null | head -n1 | grep -qE "version (7|8|n7|n8)"; then
    echo "📦 [1/4] Installing FFmpeg 7..."
    rm -rf /content/ffmpeg-colab
    git clone -q https://github.com/XniceCraft/ffmpeg-colab.git /content/ffmpeg-colab
    chmod 755 /content/ffmpeg-colab/install && /content/ffmpeg-colab/install
    rm -rf /content/ffmpeg-colab
else
    echo "✅ [1/4] FFmpeg 7 already installed"
fi

# 2. Packages & Sinhala Fonts
echo "📦 [2/4] Installing Packages & Sinhala Fonts..."
apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq fontconfig aria2 mkvtoolnix fonts-noto-core fonts-lklug-sinhala
mkdir -p ~/.fonts
rm -f /usr/share/fonts/truetype/sinhala/lklug.ttf /usr/share/fonts/truetype/lklug/lklug.ttf
cp -n $(fc-list | grep -i sinhala | cut -d: -f1) ~/.fonts/ 2>/dev/null || true
fc-cache -f

# 3. Python Packages
echo "🐍 [3/4] Installing Python Packages..."
pip install -q -U wzgram nest_asyncio aria2p fonttools tgcrypto

# 4. Download latest worker.py & launch
echo "🚀 [4/4] Launching worker.py..."
rm -f worker.py
wget -q --no-cache -O worker.py "https://raw.githubusercontent.com/hatpeti/colbconnect/main/worker.py?v=$(date +%s)"
BOT_CONFIG="$BOT_CONFIG" python3 -u worker.py
