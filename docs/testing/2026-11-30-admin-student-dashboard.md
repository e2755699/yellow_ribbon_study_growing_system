# WEB-A2 後台學生概況 dashboard

> Working doc。隨討論即時更新，作為 session 之間接續的依據。
> 規格與驗收條件以 GitHub issue 為準；本檔記錄需求原話、決定、資料設計與接續狀態。

## 🚀 接續備忘（下次打開先看這）

- **上次停在**：2026-12-01 PR #30、#55、#56 已合併並部署 Hosting（master `655abe6`）；線上示範發現缺勤警報不跨期間（見知識庫「已知問題」），待使用者決定。
- **實測**：根目錄 287 項、Widgetbook 104 項測試通過；新程式 analyze 0 issue；本機 Web（`?demo=1`）手動走過 W1～W5（週月切換、上一期、出席明細依病假與年篩選、返回首頁重抓、切月報再切回）。手動時發現「明細頁沒沿用首頁期間」已修並補測試。
- **使用者後續指示**：「dashboard你先自己依你的想法做第一版比較像讓客人看的demo…資訊架構就用那方式呈現」（指常見網站分析後台的 dashboard；依 design guideline，文件與程式不寫該產品名稱）。因此 D6、D7 採預設，不再逐題詢問，交付時列為待確認；使用者於 2026-11-30 review 時回覆「照現在這樣」，D3／D6／D7 均已確認。
- **分支**：`feat/admin-student-dashboard`，從 `origin/codex/monthly-attendance-admin`（PR #30）切出，再合併 `origin/master`（含 FB-A0～A5）。不推到 Codex 的分支。
- **依賴**：PR #30 尚未合併；本 PR 要等 #30 先合併。
- **在等**：使用者 review PR、確認 D6／D7 預設；PR #30 合併；部署 Hosting 需使用者同意。
- **不要動**（FB-A8 在 `feat/student-grade-sort` 修改中）：`lib/domain/repo/students_repo.dart`、`lib/domain/service/roster_policy.dart`、`lib/domain/service/roster_commands.dart`、`lib/domain/model/roster/roster_models.dart`、`lib/domain/model/student/`、`firebase/roster.rules`。

## 需求原話

使用者 2026-11-30：

> 然後現在後台你可以幫我做個dashboard可以看到一些學生基本資料，例如：1. 班級出席狀況 2. 請假類別比類 3. 需要重點關注學生前5位 4. 缺勤警報。風格要符合這個專案的design system喔而且設計orcompoent也要用desgin system&widgetbook

D1 回覆：

> 對同一個後台，我覺得這個dashboard應該是首頁，你自己想辦法設計嘿。

## 現況（2026-11-30 核對）

- 後台 = 月報網站 `lib/admin_main.dart`（PR #30），Firebase Hosting `yellow-ribbon-growing-admin`。登入後只有「月出席報表」一頁：`MonthlyAttendanceCubit` → `MonthlyAttendanceService` → `RosterRepository` snapshots（學生、就讀期間、出席紀錄、課次），只列帳號 `staff_access` 授權的據點。
- 出席紀錄：`attendance` 每生每日一份，`values.status` 為 `AttendanceStatus.name`（attend／late／earlyLeave／leave／absent，舊資料另有 busAbsent）；`values.leaveReason` 為事假／病假／喪假或自由文字（FB-A4 起自由文字顯示為「其他」）。
- 月報出席率：實到（出席＋遲到＋早退）÷ 有出缺席紀錄數；沒有紀錄不補缺席。
- 系統沒有「班級」欄位；App 的班級篩選就是據點（`class_locations`）。
- 沒有既有的「重點關注」「缺勤警報」規則。開學日（本學期）由 FB-A10 進行中，尚不可用。

## 差異與決定

| ID | 題目 | 決定 | 狀態 |
| --- | --- | --- | --- |
| D1 | 放在哪個後台 | 月報後台網站（同一個登入、據點權限、主題）；**dashboard 是登入後首頁**，月出席報表成為第二個功能。導航設計由我提出 | ✅ 2026-11-30 |
| D2 | 統計期間 | **2026-11-30 修正**：首頁用膠囊按鈕切「週／月」（週＝週一到週日，月＝1 日到月底；預設本週／本月，可往前後切換）。先前決定的「近 30 天」由此取代。「本學期」等 FB-A10 開學日上線後另加 | ✅ 2026-11-30 |
| D3 | 據點範圍 | 使用者未直接回答，改以訊息說明：「地區」是共通篩選之一。據點名稱即地區（例：台南永康區），因此「地區」＝據點篩選，預設全部授權據點、可切單一據點；班級出席狀況列出每個據點 | ✅ 2026-11-30（使用者確認「照現在這樣」） |
| D4 | 重點關注前 5 名的指標 | 出席＋表現綜合：關注次數＝無故缺勤次數＋每日表現 `performanceRating` 為「不佳（poor）／極差（terrible）」的次數，多者在前；同分時出席率低者在前。每列寫原因（例「缺席 2 次・表現不佳 3 次」）。期間跟首頁週／月。關注次數 0 的學生不列入 | ✅ 2026-11-30 |
| D5 | 缺勤警報門檻 | **只看連續無故缺勤 3 次以上**（status＝absent；請假、出席、遲到早退都會中斷連續；沒有點名紀錄的日子跳過不中斷）。累計次數不觸發警報 | ✅ 2026-11-30 |
| D8 | 每張卡片的明細頁 | 每張 widget 可點進明細，看到清單。明細頁篩選：時間粒度 日／週／月／年；共通分類 年級、學校、地區；各卡專屬分類（例：出席明細的缺席分類 病假／事假／無故缺勤）。細部分類由我先設計一版 | ✅ 方向 2026-11-30，細節待我提案 |
| D9 | 年級篩選資料來源 | 系統目前沒有年級欄位；FB-A8（`feat/student-grade-sort`）正在新增手動年級欄位。本功能不能改學生 model／repo，年級篩選要等 FB-A8 合併後才能接 | ⏸ 依賴 FB-A8 |
| D10 | 學校篩選資料來源 | `student_summaries` 只有姓名；學校在 `students/{id}.school`。用既有 `StudentsRepo.watch()`（snapshots，只讀，不修改該檔）取得目前在籍學生的學校；已離班學生沒有主檔時歸「未填學校」 | 待提案確認 |
| D11 | 資料更新頻率 | 使用者：「定時15分鐘抓一次新資料，但是離開再進來可以直接抓最新」；被告知與即時規則衝突後回覆「改一下規則吧那個不適用於後台」。**後台 dashboard 改為：進入（含離開再進來、切換範圍／篩選）時抓最新一次，之後每 15 分鐘重抓**；畫面顯示最後更新時間。CLAUDE.md 即時規則加註「後台網站（`lib/admin_main.dart`）不適用」，iPad App 維持即時訂閱。月出席報表維持現狀不改（不在本次範圍）。讀取成本：每次重抓都重讀整個期間，「年」粒度最貴 → 只重抓目前畫面的範圍，瀏覽器分頁隱藏時暫停 | ✅ 2026-11-30 |
| D6 | 請假類別 | 事假、病假、喪假、其他（自由文字與空白原因都算其他） | ✅ 2026-11-30（使用者確認「照現在這樣」） |
| D7 | 出席率公式 | 沿用月報（實到 ÷ 有紀錄數）；舊資料的校車缺席算無故缺勤 | ✅ 2026-11-30（使用者確認「照現在這樣」） |

## 設計（第一版）

```text
登入 → _AdminHome（BlocProvider 建立 StudentOverviewCubit..start()）
  ├─ AdminNavigationBar：學生概況｜月出席報表、示範標示、明暗、登出
  ├─ 學生概況 StudentOverviewView
  │    SystemPageHeader（週／月 OverviewPeriodSelector＋地區）→ SystemPageInfoBar（範圍、最後更新、立即更新）
  │    → 4 張 OverviewMetricTile → 班級出席狀況｜請假類別比例 → 重點關注前 5｜缺勤警報
  │    每張卡「查看報表」→ push _OverviewReportPage（SystemPage 返回）→ 回來時 reenter() 重抓
  └─ 月出席報表 MonthlyAttendanceView（原樣，只把品牌列換成共同導覽列）

StudentOverviewCubit ─ 訂閱 watchAccess／watchSites
                     └ refresh()：StudentOverviewService.fetch（每據點 students＋attendance＋performance，取一次伺服器資料）
                                 → StudentOverviewService.build（純函式，畫面／明細／Widgetbook 共用）
                       Timer 15 分鐘；pause()／resume()／reenter()
```

- 版面：寬 ≥ 960 摘要 4 欄、出席狀況（3）＋請假比例（2）、關注＋警報並排；≥ 760 關注＋警報並排；窄版單欄、摘要 2 欄（< 440 單欄）。
- 圖表顏色只用主題 token：實到 success、請假 info、無故缺勤 error；請假類別 事假 info、病假 accent3、喪假 accent1、其他 secondaryText。圖例永遠顯示，數字用文字 token。
- demo：`?demo=1` 用 `studentOverviewDemo()`（四個合成據點、46 位合成學生、去年 9 月至今平日紀錄、刻意安排兩位持續中與一位已回來的連續缺勤）；月報示範共用同一份。

## 驗收對照（issue #53）

| 驗收條件 | 自動測試（`test/student_overview_test.dart`） | 手動 |
| --- | --- | --- |
| 首頁是學生概況、可切月報再回來重抓 | 定時更新測試的 `reenter()` | W1 |
| 週／月與前後期、比較值為上一期同期 | 期間測試、上一期同期測試、定時更新測試 | W2 |
| 出席率公式、沒紀錄不補缺席 | 出席率測試 | — |
| 請假類別 | 請假類別測試 | W3 |
| 重點關注排序與原因、0 分不列 | 重點關注測試 | W3 |
| 連續 3 次才警報、請假或出席中斷 | 缺勤警報測試 | W3 |
| 明細四種、篩選正確 | 明細報表測試、篩選測試 | W4 |
| 15 分鐘更新、手動更新、最後更新時間 | 定時更新測試 | W5 |
| loading／空／錯誤 | 狀態畫面測試、更新失敗測試 | — |
| 三尺寸＋明暗截圖、無溢位 | 首頁五尺寸明暗測試（存 PNG） | W6 |
| 元件登錄、Widgetbook、build_runner | Widgetbook preview 測試、design system 契約測試 | — |

手動（Web 預覽，`?demo=1` 合成資料）：W1 導覽切換；W2 週月與前後期；W3 卡片內容與資料一致；W4 四個明細與篩選；W5 立即更新與最後更新時間；W6 1194×834／834×1194／507×768 Light／Dark 目視。正式帳號登入、真實資料、iPad Safari 待使用者驗收。

## 交付時確認的預設（2026-11-30 已確認）

使用者 review PR #55 時回覆「照現在這樣」，以下三項維持現行實作：

- D6：自由文字與空白原因都算「其他」。
- D7：舊校車缺席算無故缺勤（月報是分開列）。
- D3：「地區」＝據點。

## 變更紀錄

- 2026-11-30：建立 working doc；D1 決定 dashboard 為後台首頁。
- 2026-11-30：D2 決定月份＋近 30 天都提供。
- 2026-11-30：使用者補充三點：①首頁 by week／by month（D2 改為週／月，取代近 30 天）②每張 widget 有明細清單，篩選日→年粒度與年級／學校／地區、出席的缺席分類（新增 D8～D10；D3 由「地區」推定）③15 分鐘更新、重進抓最新（新增 D11，與即時規則衝突待決）。
- 2026-11-30：D4 決定重點關注用出席＋表現綜合；需要多讀每日表現（`performance`）紀錄。
- 2026-11-30：D5 決定缺勤警報只看連續無故缺勤 3 次以上（不採累計門檻）。
- 2026-11-30：D11 決定後台不適用即時規則：進入時抓最新、之後每 15 分鐘重抓；要同步改 CLAUDE.md 與即時訂閱知識庫（實作 task 一起交付）。
- 2026-11-30：使用者指示「先自己做第一版、給客人看的 demo、資訊架構參考網站分析後台」，停止逐題詢問；D6／D7 採預設並列入待確認。建 issue #53，完成第一版實作。
- 2026-11-30：使用者確認後台在 Firebase Hosting（`yellow-ribbon-growing-prod` 的 `yellow-ribbon-growing-admin` site），客戶在要後台；HTTP 200 已核對，正式帳號登入仍未驗收。
- 2026-11-30：使用者確認交付時列出的三項預設（D6 其他請假、D7 校車缺席算無故缺勤、D3 地區＝據點）「照現在這樣」，程式不需修改。
- 2026-11-30：使用者指示「都直接合併吧」：合併最新 master（FB-A8／FB-A10）後 325／Widgetbook 104 項通過，合併 PR #30、#55；登入頁文字修正 PR #56 合併。
- 2026-12-01：使用者同意部署：自 master `655abe6` 建置並部署 `yellow-ribbon-growing-admin`；線上登入頁與示範首頁核對正常。發現缺勤警報只算期間內紀錄，跨週／月的持續缺勤會歸零。
