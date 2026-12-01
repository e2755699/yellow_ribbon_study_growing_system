# 後台網站 CI/CD（CI-A13）

最後核對：2026-12-01。使用者要求：「老哥你能不能把這些都建成cici啊拜託你自主一點好嗎」——後台的測試、建置與部署由 CI 自動完成，合併到 master 即視為部署同意，不再逐次詢問。**只限後台 Hosting**；Firestore rules、真實資料、TestFlight 仍各自需要使用者同意。

## 流程

```
PR（改到主程式／後台／Widgetbook 等）─► verify：主程式、Widgetbook、admin_web 的 analyze＋測試
合併到 master（同樣路徑）────────────► verify ─► deploy：建置 → 部署 Hosting → 線上核對 ─► report：留言通知
```

| 項目 | 內容 |
| --- | --- |
| Workflow | `.github/workflows/admin-web.yml` |
| 觸發 | `pull_request`、`push` 到 master（只限會影響後台的路徑），以及手動 `workflow_dispatch`（在 master 上手動重跑＝重新部署該 commit） |
| 檢查 | Flutter 3.47.5；主程式 `flutter analyze`（error 擋下；既有 3 個 warning 與 info 只報告）＋`flutter test`；Widgetbook `analyze`＋`test`；admin_web 在自己的目錄 `pub get`＋`analyze`＋`test`。根目錄 `analysis_options.yaml` 排除 `admin_web/**`（CI-A11：TestFlight 只安裝主程式套件，曾因此分析失敗），**不要移除這個排除** |
| 建置 | `tool/build_admin_site.sh`（在 `admin_web/` 建置，輸出 `build/admin-web`，主程式檔名加內容雜湊） |
| 部署 | `firebase-tools@15.37.0 deploy --only hosting --config firebase.admin.json --project yellow-ribbon-growing-prod`；只部署 Hosting |
| 線上核對 | 最多 10 分鐘：線上首頁載入這次建置的 `main.<雜湊>.dart.js`，且該檔回 200 才算成功 |
| 序列化 | `concurrency: admin-hosting-deploy`，一次只部署一個；較新的 master commit 會取代排隊中的舊 run |
| 通知 | 留言到帶 `admin-deploy-notify` 標籤的 issue（沒有就自動建立），訂閱該 issue 收 Email；Run summary 同步 |

## 結果狀態

| 狀態 | 意思 |
| --- | --- |
| `ready` | 已部署，且從線上確認新版本生效 |
| `failed` | 檢查沒過（不部署），或憑證缺少、建置失敗、Firebase 拒絕部署；留言標出階段（credential／build／deploy） |
| `unknown` | Firebase 回報部署完成，但 10 分鐘內沒從線上看到新版本；請手動開網站確認或重跑 |

檢查沒過時不會部署，線上維持前一版。

## 部署憑證

- GitHub repository secret：`FIREBASE_ADMIN_HOSTING_SA`（服務帳號 JSON 金鑰）。不放在 Git、log 或對話中。
- 服務帳號：`admin-hosting-deployer@yellow-ribbon-growing-prod.iam.gserviceaccount.com`，角色只給 `roles/firebasehosting.admin`、`roles/serviceusage.serviceUsageConsumer`、`roles/serviceusage.apiKeysViewer`；沒有 Firestore、rules、Auth、Functions 權限。（Firebase CLI 的 `init hosting:github` 會多給 Auth／Functions／Cloud Run 權限，這裡刻意不用。）
- 建立或輪替（需專案擁有者；建立帳號與金鑰須使用者同意）：
  1. 本機已登入的 Firebase CLI（`~/.local/opt/firebase-tools`）＋ Node 22，執行建立帳號、授予上述角色、產生金鑰（寫到權限 0600 的暫存檔，不輸出內容）。
  2. `gh secret set FIREBASE_ADMIN_HOSTING_SA --repo e2755699/yellow_ribbon_study_growing_system < 金鑰檔`，然後刪除本機金鑰檔。
  3. 輪替時先設新 secret、跑一次手動部署確認 `ready`，再到 Google Cloud Console → IAM → 服務帳號刪除舊金鑰。
- 若 secret 未設定，deploy 會在 `credential` 階段失敗並留言，不會嘗試部署。

## 成本

公開 repository 的 GitHub 標準 runner 不收費。一次 master 部署約為 verify（三組測試）＋ deploy（建置＋部署＋最多 10 分鐘核對）。**repo 改成私有時會吃 GitHub 免費分鐘數，要重新評估**（與 TestFlight 流程相同的前提，見 [TestFlight 全自動發布](release-automation.md)）。Firebase Hosting 在 Spark 方案的免費額度內。

## 排錯與重跑

- 看 Actions 的 `Admin web` run：失敗的 step 與 Run summary。
- `credential`：secret 不存在或格式錯 → 依上方步驟重設。
- `deploy` 401／403：服務帳號角色被移除或金鑰失效 → 輪替金鑰。
- `unknown`：開網站看是否已是新版（首頁原始碼的 `main.<雜湊>.dart.js`）；或在 Actions 對 master 手動 `Run workflow` 重跑。
- 本機手動部署仍可用：`bash tool/build_admin_site.sh` 後執行同一個 `firebase deploy` 指令（見 [後台 AI 報表](admin-genui-report.md)）。
