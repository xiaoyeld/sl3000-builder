#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-}"

case "$MODE" in

  feeds)
    echo "=== 添加 Nikki 软件源 ==="

    if ! grep -q '^src-git nikki ' feeds.conf.default; then
      echo 'src-git nikki https://github.com/nikkinikki-org/OpenWrt-nikki.git;main' >> feeds.conf.default
    fi
    ;;

  menu)
    echo "=== 设置 Docker 独立一级菜单 ==="

    python3 - <<'PY'
import json
from pathlib import Path

files = [
    p for root in (Path("feeds"), Path("package"))
    if root.exists()
    for p in root.rglob("luci-app-dockerman.json")
    if p.parent.name == "menu.d"
    and "luci-app-dockerman" in p.parts
]

if not files:
    raise SystemExit("ERROR: 未找到 Dockerman 菜单文件")

old_paths = (
    "admin/services/dockerman",
    "admin/services/docker",
)

def convert(value):
    if isinstance(value, str):
        for old in old_paths:
            if value == old or value.startswith(old + "/"):
                return "admin/docker" + value[len(old):]
        return value

    if isinstance(value, list):
        return [convert(x) for x in value]

    if isinstance(value, dict):
        return {
            convert(k): convert(v)
            for k, v in value.items()
        }

    return value

for path in files:
    data = json.loads(path.read_text())
    data = convert(data)

    if "admin/docker" not in data:
        raise SystemExit(f"ERROR: 菜单结构不匹配: {path}")

    data["admin/docker"]["title"] = "Docker"
    data["admin/docker"]["order"] = 41

    path.write_text(
        json.dumps(data, ensure_ascii=False, indent=2)
        + "\n"
    )

    print("菜单修改成功:", path)
PY
    ;;

  config)
    echo "=== 启用 Nikki 和 Docker ==="

    packages=(
      nikki
      luci-app-nikki
      luci-i18n-nikki-zh-cn
      docker
      dockerd
      luci-app-dockerman
      luci-i18n-dockerman-zh-cn
      kmod-veth
      kmod-br-netfilter
    )

    for pkg in "${packages[@]}"; do
      sed -i "/^CONFIG_PACKAGE_${pkg}=/d" .config
      sed -i "/^# CONFIG_PACKAGE_${pkg} is not set$/d" .config
      echo "CONFIG_PACKAGE_${pkg}=y" >> .config
    done

    echo "软件包配置完成"
    ;;

  *)
    echo "用法: bash add-nikki-docker.sh feeds|menu|config"
    exit 1
    ;;
esac
