#!/usr/bin/env bash
set -e

PASS="$1"
if [ -z "$PASS" ]; then
    echo "❌ Password required! Usage:"
    echo "   !curl -sL https://raw.githubusercontent.com/hatpeti/colbconnect/main/run.sh | bash -s YOUR_PASS"
    exit 1
fi

ENC_BLOB="F/fgezsWCgk76gY7sZrzWEWxizwQzRcYrieOzypY8sF34F/C3KBppzxOKbhs8rXFJ6JJVzSHqEEDJoJgZvlCPnbsmNH8jez8IAK4/Mtxh7BMm/peWouv4R0ehGFo4npdY9iWNraoSNaFROYz8oOT+GcITDYHZz2hyi+zqdlTK5TuJfUMLOlCmOv0AcjDwOB3Da2N5W8k/k9FgYU8jFk+zYChv7/UjPMHU0Rpymlk+IPyhl0herSXFScrGUxuLVxAs8j3eCkOMGoY3TH9wM2qrt5Xb3pWH27eMwjCULUaqN9rmS97fnbNSfH+ZkJVxs8O/mcxUCgiWYi8PofXiY596oBh25AH+Q3V22xfyr04KJkmq9t2jQwmtqOqyFuZ3cZYQX+W+dwsu/fiZ4UK5gwteReGf25pInqwI8aoNRR03WkCF622xJfhMdBDL4r6wvMkWnN1vHsYr9TgFSYYASH1H6amnq45tn1slFr8zwKsSJEcjPgR7WZQzP0fnCh3Wv1wqtEvsw5zq8/2+Zt464nKIKECQavlKYQiwpphYCG6TyxlrgsRyxAMyqp568Cluq5p+eGx6cPChNQFqZHe7FdP3W+utdgryvOcOgzyEjmiBkarjD9EK3gwnlNEo180xk2UaexRcpVSnLRotYjtwnRGP3e5ulmUKqHRlTo8pGbspXKlEdaa8zeOaOpk6+nl2X6v+DF1qpaj69r1wtGgTVjZbc2L/RLafJ8t3w7VGwKOeMPk7Y5tuzoHMYAv3let2hteFdiv0VEUCg1ffOLrCSensr/V3lHnrEpzg3srhMpX/FSwl2YcumvSOXvgVb36HMMh99Ah4ocHGA=="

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
