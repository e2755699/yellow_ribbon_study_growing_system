#!/usr/bin/env bash
# Mac／Linux 版的 tool/build_admin_site.ps1：建置後台網站到 build/admin-web。
# 後台是獨立 Flutter 專案 admin_web（WEB-A4），以 path 依賴主程式。
#   bash tool/build_admin_site.sh [flutter-sdk-bin]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build/admin-web"
FLUTTER_BIN="${1:-$HOME/.cache/flutter-sdks/flutter-3.47.5/bin}"
export PATH="$FLUTTER_BIN:$PATH"
rm -rf "$OUT"
(cd "$ROOT/admin_web" && flutter pub get && flutter build web --release --target lib/main.dart --output "$OUT" --no-tree-shake-icons --no-wasm-dry-run)
python3 - "$OUT" <<'PY'
import hashlib, pathlib, re, sys
out = pathlib.Path(sys.argv[1])
index_p = out / 'index.html'
index = index_p.read_text(encoding='utf-8')
index = re.sub(r'<title>.*?</title>', '<title>黃絲帶管理後台</title>', index, flags=re.S)
index = re.sub(r'<meta[^>]+(?:property="og:|name="twitter:)[^>]+>', '', index)
index = index.replace('content="YellowRibbonStudyGrowingSystem"', 'content="黃絲帶管理後台"')
index = index.replace('content="Built with FlutterFlow."', 'content="學生概況、出席統計與月出席報表 PDF 下載。"')
index = index.replace('<html>', '<html lang="zh-Hant">')
# Firebase 可能把沒有版本號的 main.dart.js 快取一小時；改用內容雜湊檔名。
entry = out / 'main.dart.js'
versioned = f'main.{hashlib.sha256(entry.read_bytes()).hexdigest()[:16]}.dart.js'
(out / versioned).write_bytes(entry.read_bytes())
index = index.replace('"mainJsPath":"main.dart.js"', f'"mainJsPath":"{versioned}"')
index_p.write_text(index, encoding='utf-8')
boot_p = out / 'flutter_bootstrap.js'
boot = boot_p.read_text(encoding='utf-8').replace('"mainJsPath":"main.dart.js"', f'"mainJsPath":"{versioned}"')
if f'"mainJsPath":"{versioned}"' not in boot:
    sys.exit('Versioned admin entry was not configured.')
boot_p.write_text(boot, encoding='utf-8')
(out / 'manifest.json').write_text('{"name":"黃絲帶管理後台","short_name":"黃絲帶後台","start_url":"/","display":"browser","description":"學生概況與月出席報表"}', encoding='utf-8')
print(f'Admin site is ready in {out} (entry {versioned}; no production records bundled).')
PY
