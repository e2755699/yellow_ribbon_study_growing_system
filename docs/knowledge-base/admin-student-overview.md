# 後台學生概況 dashboard（WEB-A2）

最後核對：2026-11-30。需求、決定與驗收證據見 [working doc](../testing/2026-11-30-admin-student-dashboard.md) 與 [issue #53](https://github.com/e2755699/yellow_ribbon_study_growing_system/issues/53)。本篇只記錄已確認的規則與目前實作。2026-12-01 已從 master `655abe6`（含 PR #30、#55、#56）部署到 Hosting `yellow-ribbon-growing-admin`，線上登入後首頁即學生概況。

## 使用者確認的需求（2026-11-30）

- 放在月報後台網站（2026-12-01 起為獨立專案 `admin_web/lib/main.dart`，Firebase Hosting `yellow-ribbon-growing-admin`），**登入後首頁就是學生概況**，月出席報表為第二個功能。
- 首頁期間切換「週／月」；每張卡可進入明細，明細期間有日／週／月／年，共通篩選為地區（＝據點，2026-11-30 使用者確認）、學校、年級，各報表另有分類。
- 第一版當成給客戶看的 demo，四項內容（班級出席狀況、請假類別比例、重點關注前 5 位、缺勤警報）都要有，資訊架構採「摘要數字 → 圖表卡 → 查看報表」。
- **後台不適用 App 的即時訂閱規則**：進入時抓最新，之後每 15 分鐘重抓。

## 計算規則

| 項目 | 規則 |
| --- | --- |
| 實到 | 出席＋遲到＋早退 |
| 出席率 | 實到 ÷ 有出缺席紀錄數；沒有紀錄的日子不算缺席，與月報相同 |
| 無故缺勤 | `absent`，舊資料的 `busAbsent` 一併計入（2026-11-30 使用者確認；月報仍分開列校車缺席） |
| 請假類別 | `leaveReason` 恰為事假／病假／喪假才分類，其他文字與空白一律「其他」（FB-A4；2026-11-30 使用者確認） |
| 重點關注 | 關注次數＝無故缺勤＋每日表現 `performanceRating` 為 poor／terrible 的次數；多者在前，同分出席率低者在前；0 不列入 |
| 缺勤警報 | 依日期排序的出席紀錄中連續 3 次以上無故缺勤；請假、出席、遲到、早退中斷連續；沒有紀錄的日子跳過。仍在持續的一段優先。**跨期間**（2026-12-01 修正）：往前多讀 31 天，期間開始前就開始、在本期仍有缺勤的連續缺勤照算，缺勤期間顯示實際起日；整段都在本期之前的不列入 |
| 與上一期比較 | 本期包含今天時，上一期只算到相同天數（例：本月 1～30 日比上月 1～30 日） |
| 各據點出席率 | 不受據點篩選影響，永遠列出所有授權據點 |

## 資料讀取與更新

- `StudentOverviewCubit` 訂閱權限與據點清單（量小、攸關撤權）；出席、表現紀錄與學生姓名由 `StudentOverviewService.fetch` 讀一次伺服器確認資料（`limit: null`，沿用 locationId＋dateKey 升序索引），之後每 15 分鐘重抓。
- 換據點／學校／年級只重算不重抓；換期間才重抓新範圍。首頁讀「上一期起～本期止」以計算比較值。
- 切到月報或明細時首頁暫停；回到首頁立即重抓並重讀學生主檔。瀏覽器分頁隱藏時暫停，回到前景若已超過 15 分鐘立即補抓。
- 學校來自既有 `StudentsRepo.watch()` 的學生主檔（只讀第一筆）；只涵蓋目前在籍學生，離班學生顯示「未填學校」。主檔讀取失敗時出缺勤照常、學校篩選停用。
- 讀取成本：每次重抓都重讀整個期間，另加缺勤警報往前 31 天（`StudentOverviewService.fetchStart`）。年粒度最貴，因此只重抓目前畫面的期間，分頁隱藏時暫停。
- 首頁另有「用一句話找報表」（WEB-A3），見 [後台一句話開報表](admin-ai-report-query.md)。

## 尚未完成或依賴其他任務

- 年級篩選：2026-12-01 已接 FB-A8：`StudentsRepoProfileDirectory` 取 `StudentDetail.currentGrade`（含每年自動升級），以 `StudentGrade.describe` 的名稱（小一～高三）篩選並依年級排序；期間內都沒填年級時停用並顯示「學生資料尚未填年級」。
- 「本學期」期間：等 FB-A10 開學日。
- PR #30、#55 已合併並部署（2026-12-01）。正式帳號、真實資料與 iPad Safari 尚未驗收。
- 缺勤警報跨期間歸零的問題已於 WEB-A3（2026-12-01）修正，規則見上表。
- 月出席報表維持原本的即時訂閱，未改成 15 分鐘更新。

## 部署方式

- Windows：`tool/deploy_admin_site.ps1 -FirebaseAccount <具有專案權限的帳號>`（先 build 再只部署 Hosting）。
- Mac（沒有 PowerShell）：2026-12-01 以 bash 依 `tool/build_admin_site.ps1` 相同旗標與後處理建置 `build/admin-web`，再用本機 `~/.local/opt/firebase-tools`（Node 22）執行 `firebase deploy --only hosting --config firebase.admin.json --project yellow-ribbon-growing-prod --non-interactive`。CLI 需先由使用者 `firebase login`。只部署 Hosting，不含 Rules／Functions。
