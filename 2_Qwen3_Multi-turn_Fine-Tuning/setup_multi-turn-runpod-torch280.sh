#!/usr/bin/env bash
# =============================================================================
# setup_multi-turn-runpod-torch280.sh
#
# runpod/pytorch:2.2.0-cu1320-torch280-ubuntu2404 이미지의 Python 환경을
# Docker 없이 uv로 "같은 버전 그대로" Lambda GPU 인스턴스에 설치합니다.
#
#   - Python 3.12.3 (이미지와 같은 버전)
#   - torch 2.8.0+cu129 / torchvision 0.23.0+cu129 / torchaudio 2.8.0+cu129
#   - 이미지에 들어 있는 Python 패키지 127개를 이미지와 같은 버전으로 고정 설치
#     (이미지 레이어에서 직접 추출한 목록, 이미지 생성일 2026-11-24)
#   - 이미지의 apt 패키지(ffmpeg, build-essential, cmake 등) 설치
#   - 이미지의 주요 환경변수 적용
#   - Lambda 기본 JupyterLab 커널로 등록
#
# 사용법 (Lambda JupyterLab 터미널 또는 SSH, ubuntu 사용자로):
#   bash setup_multi-turn-runpod-torch280.sh
#
# 옵션 (필요할 때만, 환경변수로 지정):
#   ENV_DIR=...            가상환경 위치 (기본: ~/envs/multi-turn-runpod-torch280)
#                          Persistent Filesystem에 두면 인스턴스를 지워도 남습니다.
#                          예) ENV_DIR=/lambda/nfs/<이름>/envs/multi-turn-runpod-torch280
#   INSTALL_APT=0          apt 패키지 설치 건너뛰기 (기본: 1)
#   INSTALL_CUDA_TOOLKIT=1 CUDA 13.2 툴킷(nvcc)과 cuDNN 9.20도 설치 (기본: 0)
#                          torch 실행에는 필요 없음. CUDA 확장을 직접 컴파일할 때만 필요.
#
# 다시 실행해도 안전합니다.
# =============================================================================
set -euo pipefail

ENV_DIR="${ENV_DIR:-$HOME/envs/multi-turn-runpod-torch280}"
INSTALL_APT="${INSTALL_APT:-1}"
INSTALL_CUDA_TOOLKIT="${INSTALL_CUDA_TOOLKIT:-0}"

PY_VERSION="3.12.3"
TORCH_INDEX="https://download.pytorch.org/whl/cu129"
KERNEL_NAME="multi-turn-runpod-torch280"
KERNEL_DISPLAY="PyTorch 2.8 (multi-turn-runpod-torch280)"

log()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[주의] %s\033[0m\n' "$*"; }
die()  { printf '\n\033[1;31m[오류] %s\033[0m\n' "$*" >&2; exit 1; }

[ "$(id -u)" -ne 0 ] || die "root가 아닌 ubuntu 사용자로 실행하세요. (sudo 없이: bash $0)"
[ "$(uname -m)" = "x86_64" ] || die "이 환경은 x86_64 전용입니다. (GH200 같은 ARM 인스턴스는 지원하지 않음)"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# -----------------------------------------------------------------------------
# 이미지에서 추출한 패키지 목록 (수정하지 마세요)
# -----------------------------------------------------------------------------
cat > "$WORK/torch.txt" <<'EOF'
torch==2.8.0+cu129
torchvision==0.23.0+cu129
torchaudio==2.8.0+cu129
EOF

cat > "$WORK/packages.txt" <<'EOF'
anyio==4.16.0
argon2_cffi==25.1.0
argon2_cffi_bindings==26.2.0
arrow==1.4.0
asttokens==3.0.2
async_lru==2.4.0
attrs==26.1.0
babel==2.18.0
beautifulsoup4==4.15.0
bleach==6.4.0
certifi==2026.10.19
cffi==2.1.1
charset_normalizer==3.5.3
comm==0.2.3
debugpy==1.8.22
defusedxml==0.7.1
distlib==0.4.4
executing==2.3.0
fastjsonschema==2.22.3
filelock==4.2.1
fqdn==1.6.0
fsspec==2026.9.0
h11==0.16.0
hf_transfer==0.1.9
httpcore==1.0.9
httpx==0.28.1
idna==3.20
ipykernel==7.4.0
ipython==9.19.1
ipython_pygments_lexers==1.1.1
ipywidgets==8.1.8
isoduration==20.11.0
jaraco_context==6.1.0
jedi==0.20.1
jinja2==3.1.6
json5==0.17.3
jsonpointer==3.12
jsonschema==4.26.0
jsonschema_specifications==2025.9.1
jupyter_archive==3.4.0
jupyter_builder==1.3.0
jupyter_client==8.10.0
jupyter_core==5.9.1
jupyter_events==0.12.1
jupyter_lsp==2.3.1
jupyter_server==2.21.1
jupyter_server_terminals==0.5.4
jupyterlab==4.6.4
jupyterlab_pygments==0.3.0
jupyterlab_server==2.28.1
jupyterlab_widgets==3.0.17
lark==1.3.1
markupsafe==3.0.4
matplotlib_inline==0.2.2
mistune==3.4.0
mpmath==1.3.0
nbclient==0.11.0
nbconvert==7.17.2
nbformat==5.11.1
nest_asyncio2==1.7.4
networkx==3.7
notebook==7.6.3
notebook_shim==0.2.4
numpy==2.5.4
nvidia-cublas-cu12==12.9.1.4
nvidia-cuda-cupti-cu12==12.9.79
nvidia-cuda-nvrtc-cu12==12.9.86
nvidia-cuda-runtime-cu12==12.9.79
nvidia-cudnn-cu12==9.10.2.21
nvidia-cufft-cu12==11.4.1.4
nvidia-cufile-cu12==1.14.1.1
nvidia-curand-cu12==10.3.10.19
nvidia-cusolver-cu12==11.7.5.82
nvidia-cusparse-cu12==12.5.10.65
nvidia-cusparselt-cu12==0.7.1
nvidia-nccl-cu12==2.27.3
nvidia-nvjitlink-cu12==12.9.86
nvidia-nvtx-cu12==12.9.79
packaging==26.4
pandocfilters==1.5.1
parso==0.8.7
pexpect==4.9.0
pillow==13.0.0
pip==26.2
platformdirs==4.14.8
prometheus_client==0.26.0
prompt_toolkit==3.0.53
psutil==7.2.2
ptyprocess==0.7.0
pure_eval==0.2.4
pycparser==3.12
pygments==2.21.0
python_dateutil==4.0.0
python_discovery==1.9.7
python_json_logger==4.2.0
pyyaml==6.0.4
pyzmq==27.3.0
referencing==0.37.0
requests==2.34.2
rfc3339_validator==0.1.4
rfc3986_validator==0.1.1
rfc3987_syntax==1.1.0
rpds_py==2026.9.1
send2trash==2.2.0
setuptools==81.0.0
soupsieve==4.1.3
stack_data==0.6.3
sympy==1.14.0
terminado==0.18.1
tinycss2==1.5.1
tornado==6.5.10
traitlets==5.16.1
triton==3.4.0
typing-extensions==4.16.0
tzdata==2026.6
uri_template==1.3.0
urllib3==2.8.0
virtualenv==21.14.13
wcwidth==0.9.5
webcolors==25.10.0
webencodings==0.6.1
websocket_client==1.9.2
wheel==0.46.2
widgetsnbextension==4.0.16
EOF

# -----------------------------------------------------------------------------
# 1. GPU / 드라이버 확인
# -----------------------------------------------------------------------------
log "1/7 GPU 확인"
command -v nvidia-smi >/dev/null 2>&1 || die "nvidia-smi가 없습니다. GPU 인스턴스에서 실행하세요."
nvidia-smi --query-gpu=index,name,driver_version,memory.total --format=csv,noheader
DRIVER_MAJOR="$(nvidia-smi -i 0 --query-gpu=driver_version --format=csv,noheader | cut -d. -f1)"
if [ "$DRIVER_MAJOR" -lt 525 ]; then
  die "NVIDIA 드라이버($DRIVER_MAJOR)가 너무 오래되었습니다. torch cu129는 525 이상이 필요합니다."
fi
. /etc/os-release
echo "OS: $PRETTY_NAME"
[ "${VERSION_ID:-}" = "24.04" ] || warn "이미지는 Ubuntu 24.04 기반입니다. 이 서버는 ${VERSION_ID:-?} 입니다. (Python 패키지는 동일하게 설치되지만 apt 패키지 버전은 다를 수 있음)"

# -----------------------------------------------------------------------------
# 2. apt 패키지 (이미지 Dockerfile의 목록에서 서버용 패키지를 뺀 것)
# -----------------------------------------------------------------------------
if [ "$INSTALL_APT" = "1" ]; then
  log "2/7 apt 패키지 설치 (몇 분 걸릴 수 있음)"
  APT_PKGS=(
    build-essential ca-certificates cmake curl dnsutils ffmpeg file gfortran git
    gpg inotify-tools iputils-ping jq lsb-release lsof make mtr nano rsync tmux
    unzip vim wget zip zstd
    libavcodec-dev libavfilter-dev libavformat-dev libblas-dev libffi-dev libgl1
    libhdf5-dev libjpeg-dev liblapack-dev libnuma-dev libpng-dev libsm6 libssl-dev
    libswscale-dev libtiff-dev libv4l-dev libx264-dev libxrender-dev libxvidcore-dev
  )
  if [ "${VERSION_ID:-}" = "24.04" ]; then
    APT_PKGS+=(libatlas-base-dev libpostproc-dev)
  else
    APT_PKGS+=(libopenblas-dev)
  fi
  APT=(sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=600)
  "${APT[@]}" update -y
  # 이 OS에 없는 패키지는 건너뜀
  AVAILABLE=()
  for p in "${APT_PKGS[@]}"; do
    if apt-cache show "$p" >/dev/null 2>&1; then AVAILABLE+=("$p"); else warn "apt 패키지 없음, 건너뜀: $p"; fi
  done
  "${APT[@]}" install -y --no-install-recommends "${AVAILABLE[@]}"
else
  log "2/7 apt 패키지 설치 건너뜀 (INSTALL_APT=0)"
fi

# -----------------------------------------------------------------------------
# 3. (선택) CUDA 13.2 툴킷 + cuDNN 9.20 - 이미지와 같은 버전
# -----------------------------------------------------------------------------
if [ "$INSTALL_CUDA_TOOLKIT" = "1" ]; then
  log "3/7 CUDA 13.2 툴킷 + cuDNN 9.20 설치 (드라이버는 건드리지 않음)"
  case "${VERSION_ID:-}" in
    24.04) CUDA_REPO="ubuntu2404" ;;
    22.04) CUDA_REPO="ubuntu2204" ;;
    *) die "CUDA 툴킷 자동 설치는 Ubuntu 22.04/24.04만 지원합니다." ;;
  esac
  if ! dpkg -s cuda-keyring >/dev/null 2>&1; then
    curl -fsSL -o "$WORK/cuda-keyring.deb" "https://developer.download.nvidia.com/compute/cuda/repos/$CUDA_REPO/x86_64/cuda-keyring_1.1-1_all.deb"
    sudo dpkg -i "$WORK/cuda-keyring.deb"
    sudo apt-get -o DPkg::Lock::Timeout=600 update -y
  fi
  # cuda-toolkit-13-2 는 드라이버를 포함하지 않습니다.
  sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=600 install -y --no-install-recommends \
    cuda-toolkit-13-2 \
    libcudnn9-cuda-13=9.20.0.48-1 libcudnn9-dev-cuda-13=9.20.0.48-1 libcudnn9-headers-cuda-13=9.20.0.48-1
  CUDA_HOME_DIR="/usr/local/cuda-13.2"
else
  log "3/7 CUDA 툴킷 설치 건너뜀 (torch는 자체 CUDA 12.9 라이브러리를 사용)"
  CUDA_HOME_DIR=""
fi

# -----------------------------------------------------------------------------
# 4. uv + Python 3.12.3 가상환경
# -----------------------------------------------------------------------------
log "4/7 uv 준비 + Python $PY_VERSION 가상환경: $ENV_DIR"
export PATH="$HOME/.local/bin:$PATH"
if ! command -v uv >/dev/null 2>&1; then
  curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="$HOME/.local/bin:$PATH"
fi
command -v uv >/dev/null 2>&1 || die "uv 설치에 실패했습니다."

PY="$ENV_DIR/bin/python"
if [ -x "$PY" ] && [ "$("$PY" -c 'import platform;print(platform.python_version())')" = "$PY_VERSION" ]; then
  echo "이미 있는 환경을 재사용합니다."
else
  rm -rf "$ENV_DIR"
  mkdir -p "$(dirname "$ENV_DIR")"
  # 서버에 Ubuntu의 python3.12 (3.12.3)가 있으면 이미지와 똑같이 그것을 사용, 없으면 uv가 받아 옴
  BASE_PY="$PY_VERSION"
  if [ -x /usr/bin/python3.12 ] && [ "$(/usr/bin/python3.12 -c 'import platform;print(platform.python_version())')" = "$PY_VERSION" ]; then
    BASE_PY="/usr/bin/python3.12"
  fi
  uv venv --python "$BASE_PY" "$ENV_DIR"
fi
"$PY" --version

# -----------------------------------------------------------------------------
# 5. Python 패키지 - 이미지와 같은 버전으로 정확히 설치 (의존성 재계산 없이)
# -----------------------------------------------------------------------------
log "5/7 PyTorch 2.8.0+cu129 설치 (몇 분 걸립니다)"
uv pip install --python "$PY" --no-deps --index-url "$TORCH_INDEX" -r "$WORK/torch.txt"

log "6/7 나머지 Python 패키지 설치 (이미지와 같은 버전)"
uv pip install --python "$PY" --no-deps -r "$WORK/packages.txt"

echo
echo "의존성 검사:"
uv pip check --python "$PY" || warn "의존성 경고가 있지만, 이미지에도 같은 상태로 들어 있는 조합입니다."

# 이미지의 주요 환경변수 (가상환경 활성화 시 + Jupyter 커널에 적용)
ENV_VARS=(
  "PYTHONUNBUFFERED=True"
  "HF_HUB_ENABLE_HF_TRANSFER=1"
  "HF_XET_HIGH_PERFORMANCE=1"
)
if [ -n "$CUDA_HOME_DIR" ]; then
  ENV_VARS+=("CUDA_HOME=$CUDA_HOME_DIR")
fi
ACTIVATE="$ENV_DIR/bin/activate"
if ! grep -q '# multi-turn-runpod-torch280 env' "$ACTIVATE"; then
  {
    echo ''
    echo '# multi-turn-runpod-torch280 env'
    for kv in "${ENV_VARS[@]}"; do echo "export $kv"; done
    if [ -n "$CUDA_HOME_DIR" ]; then
      echo "export PATH=\"$CUDA_HOME_DIR/bin:\$PATH\""
    fi
  } >> "$ACTIVATE"
fi

# -----------------------------------------------------------------------------
# 7. Jupyter 커널 등록 + 동작 확인
# -----------------------------------------------------------------------------
log "7/7 Jupyter 커널 등록 + 동작 확인"
ENV_ARGS=()
for kv in "${ENV_VARS[@]}"; do ENV_ARGS+=(--env "${kv%%=*}" "${kv#*=}"); done
if [ -n "$CUDA_HOME_DIR" ]; then
  ENV_ARGS+=(--env PATH "$CUDA_HOME_DIR/bin:$ENV_DIR/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin")
fi
"$PY" -m ipykernel install --user --name "$KERNEL_NAME" --display-name "$KERNEL_DISPLAY" "${ENV_ARGS[@]}"

"$PY" - <<'PYEOF'
import sys, platform, torch, torchvision, torchaudio
print("Python      :", platform.python_version())
print("torch       :", torch.__version__, "| CUDA build:", torch.version.cuda, "| cuDNN:", torch.backends.cudnn.version())
print("torchvision :", torchvision.__version__, "| torchaudio:", torchaudio.__version__)
ok = torch.cuda.is_available()
print("GPU 사용     :", ok)
if not ok:
    sys.exit("GPU를 사용할 수 없습니다. nvidia-smi와 드라이버 상태를 확인하세요.")
x = torch.randn(2048, 2048, device="cuda")
print("GPU         :", torch.cuda.device_count(), "x", torch.cuda.get_device_name(0),
      "| 연산 테스트:", "OK" if torch.isfinite(x @ x).all().item() else "FAIL")
PYEOF

cat <<EOF

=====================================================================
 설치 완료!

 [Jupyter에서 쓰기]
   1) JupyterLab 브라우저 탭을 새로고침
   2) 새 노트북: Launcher에서 "$KERNEL_DISPLAY" 선택
      기존 노트북: 메뉴 Kernel > Change Kernel... > "$KERNEL_DISPLAY"

 [터미널에서 쓰기]
   source $ENV_DIR/bin/activate

 [이미지와 패키지 버전 비교]
   uv pip freeze —python $PY
=====================================================================
EOF

