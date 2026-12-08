# 名冊資料模型（PR #8／ROSTER-A2.1）

核對日期：2026-10-03。依據 `codex/roster-migration` 的 `a263265`（PR #8，尚未合併 master）。程式行號以該 commit 為準。

## 一句話

PR #8 拿掉 Cloud Function `rosterCommand`，改由 App 用 Firestore 交易直接寫入，再由 Firestore 規則驗證。**這個改動需要資料庫多幾個欄位**：新版 App 新增或異動學生時，會在同一筆交易裡自動寫好；舊版 App 建立的學生沒有這些欄位，要用回填工具補一次。

## 為什麼要多存一份

舊的 Cloud Function 可以搜尋集合，例如「找出 studentId = 小明 的入班紀錄」。Firestore 規則和 App 端的交易**不能搜尋**，只能用確切的文件路徑讀單一文件（例如 `students/小明`）。所以入班資訊除了原本的 `student_enrollments`，還要在「用學生 ID 或據點 ID 命名的文件」上各存一份，規則與交易才讀得到。

## 集合與欄位

| 集合／文件 | 一份代表 | 本次相關欄位 | 誰會讀 |
| --- | --- | --- | --- |
| `student_enrollments/{入班ID}` | 一段入班期間 | `studentId`、`locationId`、`startDate`、`endDateExclusive`、`startKnown` | 原始紀錄；查詢用 |
| `students/{學生ID}` | 學生 | `enrollmentTimeline`（這位學生所有入班期間）、`timelineSites`（曾待過的據點）、`enrollmentRevision`、`revision` | 規則確認「這位學生當天在這個據點」（`firebase/roster.rules:117`） |
| `student_summaries/{學生ID}` | 學生摘要 | `enrollmentTimeline`、`locationIds`、`name`、`grade`、`gradeSchoolYear` | 規則判斷老師能不能看這位學生；與 `students` 交叉核對。學生列表與每日名冊依這裡的年級、姓名排序（FB-A8） |
| `yellow_ribbon_counts/{學生ID}` | 學生的緞帶餘額 | `locationIds`（所屬據點）；`totalCount`／`usedCount` 不因本次改動變更 | 規則確認老師對該學生的據點有權限（`roster.rules:329`） |
| `membership_indexes/{據點ID}` | 一個據點 | `entries`（這個據點所有入班期間，key 為入班 ID）、`changedEnrollmentIds` | 存出席／表現時，交易讀整個據點的名冊（`lib/domain/roster/roster_commands.dart:296`）；規則核對入班紀錄（`roster.rules:36`） |
| `app_config/roster` | 全域閘門 | `status`、`legacyWritesBlocked`、`clientWritesEnabled` | 切換期間控制能不能寫入 |
| `app_config/school_year` | 開學日（年級升級日） | `startMonth`、`startDay`、`updatedBy`、`updatedAt` | 只有 manager／owner 能寫；沒有文件時用 9 月 1 日（FB-A10 #51） |
| `roster_orders/{據點ID}` | 一個據點的學生手動順序 | `studentIds`（最多 1000 筆）、`updatedBy`、`updatedAt` | 該據點的老師與管理者能讀寫；空清單＝恢復年級、筆畫排序（FB-A9 #40） |

## 哪個操作寫哪些文件

都在 `lib/domain/roster/roster_commands.dart`，每個操作是一筆交易，全部成功或全部失敗；另寫一份 `record_operations/{操作ID}` 作為收據，重試時不會重複寫入。

| 操作 | 寫入 |
| --- | --- |
| 新增學生 `enrollStudent`（`:552-618`） | `students`、`student_enrollments`、`student_summaries`、`yellow_ribbon_counts`（0／0）、`membership_indexes/{據點}` |
| 轉據點／結束就讀／更正期間 `changeEnrollment`、`correctEnrollment`（`:648` 起） | 相關的 `student_enrollments`、`students` 的時間軸、`student_summaries`、`yellow_ribbon_counts.locationIds`、受影響據點的 `membership_indexes` |
| 存出席或表現 `saveRecord(s)`（`:273` 起） | `attendance_records`／`performance_records`；評分影響緞帶時一併更新 `yellow_ribbon_counts`。寫入前讀 `membership_indexes/{據點}` 確認學生當天在名冊上 |
| 修改學生資料 `updateProfile`（`:479`） | `students`；改名或改年級時同步 `student_summaries` 的 `name`、`grade`、`gradeSchoolYear` |
| 兌換緞帶 `redeemRibbon`（`:820`） | `yellow_ribbon_counts`、`ribbon_events` |
| 設定課堂 `setSession`（`:454`） | `class_sessions/{日期}.{據點}` |

一致性：規則會在同一筆交易的寫入後，比對 `students`、`student_summaries`、`yellow_ribbon_counts` 的時間軸與據點是否相同（`roster.rules:326-329`），不一致就整筆拒絕。

## 舊資料怎麼補

- 工具：`tool/migrations/roster-client-admin.cjs`（export → plan → apply → verify），流程見 PR #8 的 `docs/testing/2026-10-03-roster-client-cutover.md`。只新增上表的欄位，不刪資料，也不改出席、表現與緞帶數量。
- **新正式專案 `yellow-ribbon-growing-prod`**：2026-10-03 經使用者同意先跑一次；2026-10-04 01:44 最後同步後再跑一次：92 份寫入（學生 30、摘要 30、緞帶 30〔其中 1 位原本沒有緞帶紀錄，補建 0／0〕、據點 2），verify 通過，緞帶數量不變，之後開放寫入。依使用者決定，舊專案沒有凍結。
- **舊專案 `test-o9g27r`**：未回填，仍由舊版 App＋`rosterCommand` 使用。

## 已知問題與修正

- **當天入班當天離班／轉據點（2026-10-04 修正，`990c2da`）**：封存或轉據點會把舊期間的結束日設成生效日。生效日等於入班日時，期間變成零天，被 `roster.rules:388` 的 `startDate < endDateExclusive` 拒絕，整筆交易失敗，App 顯示「沒有操作權限」。修正方式：`_membership` 先檢查，不符合就回傳 `same-day-enrollment`，訊息是「這位學生今天才入班，離班或轉據點最早要從明天開始生效」。規則沒有改。若要改成「當天封存視為取消入班」，規則也要一起改，需使用者決定。
- **App 與規則檢查不一致的風險**：這次的 bug 屬於「App 允許、規則拒絕」。規則拒絕一律回傳 permission-denied，畫面看不出真正原因。建議逐一比對每個操作的 App 端檢查與規則（已建議 Codex 做）。

## Firestore rules 部署：合併即部署（2026-12-01 起）

- **決定**：使用者 2026-12-01 選擇「合併就自動部署」。`firebase/roster.rules` 有改動的 PR 合併進 master，就會部署到正式專案，不再另外詢問。寫入真實資料仍要每次同意。
- **流程**：`.github/workflows/rules-deploy.yml` 在 master 的 `firebase/roster.rules` 或 workflow 本身有變動時執行，也可以手動觸發。
  - 先呼叫 `rules-tests.yml` 跑全部 rules 測試，失敗就不部署。
  - 通過後用 Firebase Rules REST API 建立 ruleset 並更新 `cloud.firestore` release。
  - 部署完讀回確認：release 指向新的 ruleset，內容與 `firebase/roster.rules` 逐字相同。結果寫在 run summary。
- **權限**：
  - 服務帳號 `github-rules-deployer@yellow-ribbon-growing-prod.iam.gserviceaccount.com` 只有 `roles/firebaserules.admin`，不能讀寫資料。
  - GitHub 透過 Workload Identity Federation 取得短效 token（pool `github`、provider `rules-deploy`），不存任何金鑰。
  - provider 只接受這個 repo（id 965813973）在 `refs/heads/master` 執行的 `rules-deploy.yml`。其他 workflow、分支與 fork 都拿不到 token。
- **發版順序**：App 需要新 rules 時，等「Deploy Firestore rules」run 成功後，才推 `testflight/*` tag。
- **手動備援**：這台 Mac 的 firebase-tools 仍可部署：`firebase deploy --only firestore:rules --config firebase/roster.deploy.json --project yellow-ribbon-growing-prod`。
- **回復**：改回舊版 rules 的 PR 合併後會自動部署。緊急時可以手動觸發 workflow，或用 CLI 部署舊版。

## 每日表現欄位（FB-A6 #37、FB-A7 #38、FB-A12 #66，2026-12-01）

- **已確認需求**：北區 2026-12-01 回覆：
  - 數學、國文、英文、社會四科拿掉，改成課業完成度、情緒表現、人際互動、活動參與。
  - 課業完成度用「全部完成／未完成／缺帶／無功課」四個選項，其餘 1～5 分。
  - 學習態度（1～5 分）、整體表現、品格標籤保留。
- **欄位**：都存在 `performance_records.values`，都可以不選。
  - `homeworkStatus`：值是 `allDone`、`notDone`、`notBrought`、`noHomework`，對應 `HomeworkStatus`。
  - `learningAttitudeRating`、`emotionRating`、`interactionRating`、`participationRating`：整數 1～5。
- **停用欄位**：`classPerformanceRating`（FB-A5）與四科 `math`／`chinese`／`english`／`socialPerformanceRating` 不再顯示。
  - 舊分數保留，個人歷史只在該月有舊分數時顯示月平均。
  - rules 與 `RosterCommands` 仍接受這些欄位，舊版 App 照常儲存。
- **畫面順序**：整體表現、課業完成度、學習態度、情緒表現、人際互動、活動參與、備註、品格標籤（`PerformanceRecordCard`）。
- **rules 的運算量上限**：
  - 一筆每日表現的 rules 檢查，要在 30 筆整批寫入時仍低於 Firestore 每筆 1000 個運算式的上限。
  - 第一版直接加 5 個 `score()` 檢查就超過了：CI 的整班最大寫入和真實 Dart 交易重放都被拒。
  - 現在新欄位用 `in [...]` 清單檢查，停用的分數只在有變更時才檢查（`performanceItems`／`retiredScores`）。
  - 之後再加欄位時，要跑 `roster.client.rules.test.cjs` 的整班最大寫入與 planner 重放。
- **上線順序**：先部署 rules，再發 App。舊 rules 不認得新欄位，新版 App 儲存每日表現會整筆被拒。
- **部署**：2026-12-01 16:16 經使用者同意部署到 `yellow-ribbon-growing-prod`（ruleset `d4d33d68` → `b50b27b1`），讀回與 master 一致；部署前的版本備份在 repo 外。
- **未驗**：rules 由 GitHub Actions 的 emulator 測試（98 項通過）；iPad 實機儲存新項目尚未驗收。

## 年級與排序（FB-A8 #39、FB-A10 #51，2026-11-30）

- **已確認需求**：使用者 2026-11-30 決定新增手動年級欄位，不用生日推算；年級放在表單「學校」右邊同一排；每年開學日自動升一級，開學日由管理者設定，老師看不到這個設定。
- **資料**：`students` 和 `student_summaries` 都存 `grade`（1～12，小一～高三）與 `gradeSchoolYear`（填寫時的民國學年度）。兩個欄位一起填、一起清除；同一筆交易同步寫入兩份文件，rules 比對兩邊一致。
- **自動升級不改資料**：現在年級＝`grade`＋（目前學年度－`gradeSchoolYear`）。目前學年度從 `app_config/school_year` 的月日起算。超過 12 顯示「請更新年級」。這樣做不需要排程或 Cloud Functions，Spark 方案也能用。
- **排序**：學生列表（`StudentsRepo.watch`）與每日名冊（`RosterPolicy.members`）都用 `StudentOrder.compare`：年級由低到高，沒填或超過高三排最後；同年級依姓名筆畫；再相同依學生 ID。據點有手動順序時，再套用下一段的手動順序。
- **筆畫**：用 Big5 字序表 `lib/domain/utils/stroke_order_table.g.dart`，由 `tool/generate_stroke_order_table.py` 產生。Big5 常用字依筆畫、同筆畫依部首排列；次常用字排在常用字之後，不在 Big5 的字再排在後面。
- **相容**：沒填年級時，新增學生不送年級欄位，所以舊 rules 下仍能新增學生；舊版 App 只改姓名不會動到年級。新版 App 要先部署 rules，才能存年級與開學日。
- **正式部署（2026-11-30 17:57，使用者同意後）**：`firebase deploy --only firestore:rules --config firebase/roster.deploy.json --project yellow-ribbon-growing-prod`。部署前線上是 ruleset `97b05140`，內容與 `a6c5a36` 的 `roster.rules` 相同（只差 Windows 換行）。部署後是 ruleset `d4d33d68`，讀回的內容與 master `655abe6` 的 `roster.rules` 逐字相同；indexes 未變動。編譯時有 3 個警告，部署前就已存在。要回復時，用 `git show a6c5a36:firebase/roster.rules` 的內容重新部署。
- **未驗**：rules 由 GitHub Actions 的 emulator 測試，部署後只核對了讀回的內容；iPad 實機存年級與開學日尚未驗收。

## 學生手動順序（FB-A9 #40，2026-12-08）

- **已確認需求**：北區 11/06 問能不能自己調整學生順序。使用者 2026-12-08 決定用 issue #40 的預設做法直接做，不等客戶回覆怎麼排。
- **資料**：每個據點一份 `roster_orders/{據點ID}`，存 `studentIds`（學生 ID 依序排列）、`updatedBy`、`updatedAt`（伺服器時間）。沒有文件或清單是空的，就照年級、筆畫排序。
  - 不存在學生文件上：順序是據點的設定，存在學生身上要一次改很多筆，學生換據點也會亂。issue #40 原本寫「學生主檔白名單加排序欄位」，實作改成這份文件，學生主檔和白名單都沒動。
- **套用規則**（`StudentOrder.applyManual`）：先照 FB-A8 排好，再把清單裡的學生依清單順序排前面；不在清單裡的（新加入的學生）照 FB-A8 順序排在最後；清單裡已經不在名冊的 ID 直接略過。
- **哪裡用到**：學生資料列表（`StudentsCubit`）與每日出席、每日表現的名冊（`DailyRosterService` → `RosterPolicy.members`）訂閱同一份文件，所以所有 iPad 即時同步。
- **誰能改**：該據點的老師和管理者（`inSite(loc)`）。學生資料頁的「調整順序」只在選了一個據點、或帳號只有一個據點時出現；「全部據點」而且有多個據點時不套用手動順序，也不顯示按鈕。已離班學生不在調整清單裡。
- **操作**：「調整順序」→ 拖曳右側把手 →「儲存順序」；「恢復依年級、筆畫排序」寫入空清單。儲存失敗時視窗不關，顯示錯誤，可以再試。
- **rules**：`firebase/roster.rules` 的 `match /roster_orders/{loc}`，欄位只允許上面三個、`updatedBy` 必須是自己、`updatedAt` 必須是伺服器時間、清單最多 1000 筆。也受 `enabled()`（帳號停用、全域閘門）限制。測試在 `firebase/tests/roster.client.rules.test.cjs`。
- **相容**：舊版 App 不讀這份文件，照舊依年級、筆畫排序；新版 App 在 rules 部署前讀不到文件，也會照年級、筆畫排序。
- **正式部署（2026-12-08）**：PR #77 合併後 `rules-deploy.yml` 自動部署到 `yellow-ribbon-growing-prod`，ruleset `6f15a05e` → `db26ec61`，讀回內容與 master `5aab33a` 的 `roster.rules` 相同。rules 測試 106／106 通過。App 是 TestFlight 1.0.1 (24)（標籤 `testflight/2026-12-08-manual-order`）。
- **未驗**：iPad 實機拖曳、兩台 iPad 即時同步，等使用者驗收。
