# 黃絲帶任務索引

本表為任務總覽的固定 ID 索引，初始範圍為本次名冊／Firebase 改造、TestFlight、CI/CD 與交付收尾。可用一般聊天「列出任務」查詢；另已建立 `$dashboard` 技能，原生 `/dashboard` 選單入口尚未完成。其他功能在後續查詢發現明確任務時持續補登，不表示已盤點專案全部歷史工作。
初始核對日期：2026-10-03（Asia/Taipei）。進度是證據快照，每次查詢須重新核對，尤其 CI 正在執行。

| ID | 原始 mapping | 任務 | 狀態 | 負責 | 分支 | 進度簡述 | 下一步／阻擋 | 最後核對 | 來源 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| MIG-A1 | 協會帳號搬遷 | Firebase 歸屬與管理權移交協會 | 待驗收 | Claude Code | 無程式分支（雲端操作） | test-o9g27r 已移入 yellowribbon.org.tw 組織，gcloud 核對 parent 正確；Owner 為 協會管理帳號＋個人帳號；Firestore 14 集合共 681 份與搬遷前備份一致、Auth 4 帳號、CI Cloud Run Ready／Tasks RUNNING；組織政策檢查依使用者決定跳過；帳單維持個人帳戶（0 元方向改走 MIG-A6） | 使用者 iPad 驗收 App 登入與出席／表現讀寫；協會管理帳號 從 Super Admin 降權（待辦）；CI 重新部署失敗先查 allowedPolicyMemberDomains | 2026-10-03 | [執行紀錄](C:/WorkSpace/yellow_ribbon_study_growing_system/docs/knowledge-base/backend-migrations.md)；備份 C:/WorkSpace/yellow_ribbon_backups/2026-10-03-pre-org-move/ |
| MIG-A2 | 協會搬遷下一步 | 附件改存協會共用雲端硬碟 | 進行中 | Codex | codex/drive-worker-poc／PR #29（草稿；舊規劃 #24） | 10/06 28068fa 已接 App 頭像／附件入口；App 255、Widgetbook 62、Worker 18 通過；新版 Worker 已部署；此前真實 PNG/PDF 上下載比對通過 | TestFlight 1.0.1 (19) 已上傳，Apple 處理中（verify 37401260064 自動查驗）；僅指定測試學生，iPad、清理／拒絕權限、CPU、A/C／Source UI 待驗／待做；未合併 | 2026-10-06 | docs/testing/2026-10-06-drive-worker-poc.md |
| MIG-A3 | Supabase 搬遷計畫 | Supabase 搬遷範圍與方案整理 | 未開始 | Claude Code（待接手；Codex 已調查） | 未指定 | 找回 2026-09-17 theme 可替換要求；只有 DesignSystemRepository 替換說明，未找到全系統搬遷方案或實作 | 先讀來源欄的「交接全文」及「原始對話」再接手；釐清遷移範圍、目標與時程，盤點 Auth／資料／Realtime／原子儲存／權限並規劃回復 | 2026-10-03 | [交接全文](C:/WorkSpace/yellow_ribbon_study_growing_system/docs/knowledge-base/backend-migrations.md)；[原始對話](C:/WorkSpace/yellow_ribbon_study_growing_system/docs/testing/2026-10-03-backend-migration-session-excerpts.md)；兩份皆在本機主 checkout、尚未提交，其他 worktree 讀此絕對路徑；雲端／其他電腦須先取得文件，不可只憑摘要執行 |
| MIG-A4 | 0 元化 | 移除 Blaze 依賴的 1st gen Functions | 進行中 | Claude Code | 未指定 | App 程式沒有 FCM 或推播程式碼；addFcmToken、sendPushNotificationsTrigger 近 30 天 0 次呼叫，可刪；rosterCommand 仍在使用；新 prod 專案不部署任何 Function | 待使用者同意後刪除舊專案的兩個推播函式；rosterCommand 等 MIG-A6 切換完成後再刪 | 2026-10-03 | [執行紀錄](C:/WorkSpace/yellow_ribbon_study_growing_system/docs/knowledge-base/backend-migrations.md) |
| MIG-A5 | 0 元化 | 備份改用腳本 | 待驗收 | Claude Code | chore/spark-prod-cutover（[PR #21](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/21)） | gs://test-o9g27r-backups 已下載到本機（9 個檔案、500,855 bytes，大小一致）；新增 tool/backup/firestore-backup.cjs，已實跑新專案 681 份並附 SHA-256 | 使用者 review PR #21；同意後刪除 test-o9g27r-backups bucket；決定排程方式（公開 repo 的 artifact 不可放學生資料） | 2026-10-03 | [執行紀錄](C:/WorkSpace/yellow_ribbon_study_growing_system/docs/knowledge-base/backend-migrations.md) |
| MIG-A6 | 0 元化 | 建立 Spark production 專案並切換 | 待驗收（帳號授權已修復） | Claude Code（搬遷）／Codex（授權修復） | codex/roster-migration（[PR #21](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/21) 已於 10/04 併入 PR #8 分支，待 PR #8 合併 master） | 已切換：yellow-ribbon-growing-prod（Spark、asia-east1、在協會組織內）；10/04 01:44 依使用者決定不凍結舊專案，最後同步 681 份、A2.1 回填 92 份並驗證，開放寫入；Auth 4 帳號以原 SCRYPT 匯入，使用者已用新版登入並新增學生，五份資料一致；TestFlight 1.0.1（16）已上傳（含 990c2da 與 e6b7091，220 項測試通過）  10/05 唯讀：prod 學生31／出席213／表現55、索引READY；新協會Auth UID缺staff_access，既有權限仍掛舊UID。  10/05 22:37 使用者核准後create-only補齊新協會UID的active／manager／北區＋永康權限，寫入後GET核對成功，前後紀錄已本機備份。 | 客戶重試或重新登入，驗收兩據點、學生、歷史出席／表現及儲存；僅授權文件已修復，未完成客戶session實測。Auth／staff一致性檢查與錯誤提示改善未實作；保留雙iPad、舊庫只加不蓋補搬及PR #8合併待辦。 | 2026-10-05 | [執行紀錄](C:/WorkSpace/yellow_ribbon_study_growing_system/docs/knowledge-base/backend-migrations.md)；[PR #21](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/21)；文件 [PR #23](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/23) |
| MIG-A7 | 0 元化 | test-o9g27r 降為 dev | 未開始 | Claude Code | 未指定 | 目前 FlutterFlow 遺留群組 仍有 editor／Functions 管理權；帳單連 個人帳號 個人帳戶 | MIG-A6 切換後：移除 FlutterFlow 群組權限、決定拔帳單或維持、改顯示名稱 | 2026-10-03 | [執行紀錄](C:/WorkSpace/yellow_ribbon_study_growing_system/docs/knowledge-base/backend-migrations.md) |
| CI-A9 | 0 元化 | CI 通知移出 GCP | 待驗收 | Claude Code | master（PR #20 已合併；文件 [PR #22](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/22)） | PR #20 於 2026-10-03 合併 master：GitHub 輪詢 App Store Connect、issue 通知，舊 notifier 改為選用、可並行；71 項 node 測試通過；知識庫、操作文件、skill 在 PR #22 補上 | 下一次從已合併 master 的分支發版時做新舊並行比對（10/4 那次 cutover 分支還沒有 artifact 步驟，會誤報「驗證流程未完成」）；穩定後刪 YR_CI_URL／YR_CI_TOKEN 並停用 GCP 資源 | 2026-10-03 | [執行紀錄](C:/WorkSpace/yellow_ribbon_study_growing_system/docs/knowledge-base/backend-migrations.md)；[PR #20](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/20) |
| NET-A1 | PR #8 逾時 review | App 網路請求統一 60 秒等待上限 | 待驗收 | Codex（side conversation） | codex/roster-migration（PR #8，4426eee） | 已提交推送：業務請求 60 秒、訂閱首次有效回應期限、未知寫入保留；App 208／Widgetbook 60／設計系統 gate／Web release 通過 | 使用者 review 與原生斷網驗收；未部署、未合併 master | 2026-10-03 | docs/testing/2026-10-03-network-timeouts.md |
| AUTH-A1 | 帳號切換 | 首頁登出入口與登入狀態驗證 | 已合併／已發布／待實機驗收 | Codex | master（PR #25，a6c5a36；含PR #27） | 首頁登出與受保護路由已完成；App236／Widgetbook62／設計系統檢查通過；build18含登出與同日封存，Apple已確認內測可更新。10/06核對master產品與build18一致 | 原生iPad Firebase登出→換帳號待確認；THEME-A1、自動建帳授權不在本次；本聊天已收尾 | 2026-10-06 | docs/testing/2026-10-05-home-sign-out.md；PR #25、#27；TestFlight 1.0.1(18) |
| THEME-A1 | 登出與裝置主題 | 保留最後選用的完整已發布主題 | 未開始 | Codex（修正登入頁紫色按鈕） | 未指定（尚無實作分支／PR） | 需求已確認，程式尚未實作：裝置仍只存主題 ID，登出會失去自訂主題內容。本項未納入 PR #8／#19，也不依賴業務訂閱改造 | 實作完整已發布主題的裝置保存與還原，驗證登出／未登入重開保留、登入後同步及草稿隔離；不需等待完整登出規格 | 2026-10-03 | docs/testing/2026-10-03-subscription-docs.md（PR #19 任務接續，非主題實作）；thread 01a0d93f-430f-7963-bc70-020ab3075e82；DesignSystemStore／FirebaseDesignSystemRepository |
| DOC-02 | 訂閱架構分享 | 訂閱架構團隊文件交付 | 已完成 | Codex（原稿：查詢 Firebase 搬遷進度；補充：修正登入頁紫色按鈕） | PR #8 a263265（原稿已交付）／PR #19 f7ae6f5（獨立補充總覽） | 已核對另一串原稿補交與結案對話，恢復原稿交付完成；PR #19 改用 overview 獨立路徑，不覆蓋 PR #8 原稿。補充文件 17 個相對連結／15 個固定來源檢查通過 | 原稿交付無待辦；PR #8／#19 review 與合併另行追蹤，補充整理不重開原稿交付，也不代表 THEME-A1／ROSTER 完成 | 2026-10-03 | docs/testing/2026-10-03-subscription-docs.md（PR #19）；thread 01a0ff7f-07f1-7fb0-ac2b-5d697c2f509c 的 DOC-02 結案對話；a263265、f7ae6f5 |
| DOC-01 | 專案知識庫 | 建立名冊與出席知識庫 | 已完成 | Codex | 未提交（主工作目錄） | 已建立索引與出席資料流程，區分已確認規則、現況及待決事項；AGENTS 已加入查閱入口 | 隨使用者確認持續維護，建立文件不代表相關功能已驗收 | 2026-10-03 | S11 |
| CI-A8 | CI 知識交付 | 同步知識庫、操作文件與可重用 skill | 已完成 | Codex | codex/ci-knowledge-handoff（PR #18） | 知識庫、CLAUDE／AGENTS 規則與可重用 skill 已 commit／push，PR #18 已合併 master | skill 驗證、17 個文件連結及差異檢查通過；其他任務草稿另行交付 | 2026-10-03 | docs/knowledge-base/release-automation.md |
| ROSTER-A1 | 名冊 A1 | 防止破壞性寫入 | 待驗收 | Codex | codex/roster-migration（PR #8） | 程式與回歸通過，已隨新版發布 | 整合原生手動驗收 | 2026-10-03 | S1 |
| ROSTER-A2 | 名冊 A2 | 新資料契約、授權與遷移工具 | 已完成 | Codex | codex/roster-migration（PR #8） | 模型、後端、工具測試通過；正式權限與索引已部署並核對 | 後續權限實機驗收見 ROSTER-A6 | 2026-10-03 | S1、S3 |
| ROSTER-A3 | 名冊 A3 | 共同名冊、生命週期與訂閱 | 待驗收 | Codex（查詢 Firebase 搬遷進度） | codex/roster-migration（PR #8） | 已實作，正式名冊及索引查詢通過 | 兩裝置新增同步、轉點與封存流程 | 2026-10-03 | S1 |
| ROSTER-A3.1 | 名冊 A3 驗收 | 雙 iPad 即時同步與未儲存修改 | 未開始 | Codex | 未指定 | 已列 10 個驗收案例，實際執行 0/10；涵蓋訂閱、草稿、同欄位後存覆蓋、延遲與重連 | 依案例進行雙 iPad 驗收並保存證據；不將案例撰寫當成測試通過 | 2026-10-03 | S9 |
| ROSTER-A2.1 | 架構、資料與儲存改造（合併追蹤） | 移除 rosterCommand 並改為整批儲存 | 待修正／待驗收 | Codex（查詢 Firebase 搬遷進度） | codex/roster-migration（PR #8，e041766） | 已 commit／push 並更新 PR #8；保留 App 獎勵計算、整批交易及據點限制；App 197、Widgetbook 60、Rules 56、回填 12，另獨立 review 26 項通過；PR review 簡化 Activity Cubit，移除 Completer／輪次；全套 197 通過；Cubit 訂閱知識庫與跨專案 skill 已交付，範例 13 項通過、已安裝並打包；教學已補完整 snapshots→Repository→Service→Cubit→Widget 與取消所有權；10/04 e6b7091 修復學生表單暫時錯誤清空及新增重試舊 payload，25 項相關測試通過（新增 11 項），待實機驗收；10/04 a23343f 統一名冊相關訂閱暫時錯誤保留資料／草稿，App 230、Widgetbook 62 與 gate 通過；7f2c325 記錄 App／Rules 另 4 項边界落差，尚未修復；已記錄 Claude 990c2da 的協作限制；b0f5388 刪除退役 roster-functions，遷移依賴與測試移到 tool/migrations，14 項本機＋6 項 Emulator 通過；111e0c9 清除 47 個未使用 App 檔及舊註冊，App 216／Widgetbook 62／gate 通過（移除 14 個退役實作案例），分析 0 error／3 個既有 warning，已推 PR；11a3fd3 納入 Claude 同日入班保護，e041766 將 14 檔移回 bloc/service/repo/model/utils；App 217、Widgetbook 62、gate 通過，搬移除 import 外內容不變 | 已納入 990c2da；修復未來轉點／有限結束日／停課恢復等比對缺口；PR review 與 iPad 驗收待完成。未合併或部署 | 2026-10-04 | PR #8；067a702 實作、4a35453 流程、843a475 訂閱簡化；docs/testing/2026-10-02-student-roster-integrity.md、docs/testing/2026-10-03-roster-client-cutover.md；e13c92d、docs/knowledge-base/cubit-stream-subscription.md；1cc7fb4 架構教學；docs/testing/2026-10-04-roster-app-rules-parity.md |
| ROSTER-A2.2 | PR #8 bug（同日入班） | 當天入班可當天離班／轉據點 | 已合併／已部署／已發布／待實機驗收 | Codex | master（PR #27→#25，a6c5a36） | PR24 a5d2d0e程式已整合；App236／Widgetbook62／Rules48（含47筆Dart交易重放）通過。Web正式卡片同日封存後退出名冊、封存篩選可查；Rules97b05140已部署，1.0.1(18)於10/06 00:27確認內測可用。master產品與發布來源1d39ea4一致 | iPad當日新增→封存與雙裝置同步待確認；未直接刪改正式學生；PR24的Drive規劃仍獨立保留，本聊天已收尾 | 2026-10-06 | docs/testing/2026-10-04-same-day-enrollment.md；PR #27、#25；release37337859877／verify37339955798 |
| ROSTER-A5 | 名冊 A5 | 出席、表現、歷史與統計整合 | 待驗收 | Codex | codex/roster-migration（PR #8） | 已发布；30 份學生及 267 筆歷史解析成功 | 原生業務流程、附件端到端驗收 | 2026-10-03 | S1、S2 |
| ROSTER-A5.1 | 放假日處理 | 放假日不得計缺席或應出席次數 | 未開始 | Codex | 未指定 | 已建立工作範圍與 8 項驗收案例，0/8 執行；目前未證實所有統計路徑是否誤計 | 盤點統計、確認不上課操作與權限，再實作並驗證雙 iPad 同步 | 2026-10-03 | S12 |
| ROSTER-A6 | 名冊 A6 | 設計系統與 iPad 驗證 | 待驗收 | Codex | codex/roster-migration（PR #8） | App 153／Widgetbook 57 測試與 Web 視覺操作通過 | 原生觸控、鍵盤與完整實機驗收 | 2026-10-03 | S1、S2 |
| ROSTER-A7 | 名冊 A7 | 演練、正式切換與對帳 | 待驗收 | Codex | codex/roster-migration（PR #8） | 備份、授權清理、正式遷移與 633 項核對完成；舊寫入已封鎖 | 原任務完整雙裝置與故障回復演練未齊 | 2026-10-03 | S1、S3 |
| RELEASE-01 | TestFlight 發布 | 發布 1.0.1（11） | 已完成 | Codex | codex/student-roster-integrity | Apple 內部群組正在測試，已有安裝紀錄 | 新版 CI 發布另列 CI-A3 | 2026-10-03 | S2 |
| RELEASE-02 | 商店截圖修正 | 原生 iPad 截圖等待資產載入回 master | 已完成 | Codex | 未指定 | PR #3 有衝突且 Flutter 停在 3.24.5，已關閉；PR #11 從 master 重新帶入，截圖專用 workflow 改用 3.47.5，已合併（4a0036a） | 無；尚未用 3.47.5 實跑原生截圖，使用者決定暫不驗證，下次更新商店截圖時再跑 | 2026-10-03 | S14 |
| CI-A1 | CI/CD A1 | API 授權與簽章接入 | 已完成 | Codex | codex/student-roster-integrity | 雲端 Mac runner 以 API 與簽章建置上傳 1.0.1 (12)，所有 steps success | CI 專用變更已由 PR #12 合併 master | 2026-10-03 | S4 |
| CI-A2 | CI/CD A2 | Apple 驗證、自動觸發與通知 | 已完成 | Codex | codex/student-roster-integrity | 正式 build 13 webhook → 內測 API → 寄信成功；Google Monitoring 隔離故障告警使用者已確認收到 | 新版 GitHub／美國区切換另見 CI-A5 | 2026-10-03 | S4 |
| CI-A3 | CI/CD A3 | 自動建置、發布與通知實跑 | 已完成 | Codex | codex/student-roster-integrity | 10:38 tag 觸發 → 10:51 查驗與通知完成（約 13 分），1.0.1 (12) 在內部群組測試中，無人工補寫 | CI 已由 PR #12 獨立合併；產品 PR #9 未夾帶 | 2026-10-03 | S4 |
| CI-A4 | CI 等待成本 | 移除 Codemagic 查驗等待 | 已完成 | Codex | codex/student-roster-integrity | 已部署；60 項測試通過；pending 不開 CI，通知約 38／35 秒；已補 CHANGELOG | CI 已由 PR #12 合併；build 13 已再驗；免費方案見 CI-A5 | 2026-10-03 | S13 |
| CI-A5 | CI 免費方案 | 現有帳號內降低發布及通知費用 | 已完成 | Codex | codex/release-ci-free-tier | GitHub run 37102288760 完整發布 1.0.1（14）；US webhook／API／通知成功，舊 CI 服務與映像庫已清理 | PR #12、#14 已合併；正常用量預估在共享免費額度內，非整帳戶零元保證 | 2026-10-03 | docs/testing/2026-10-03-ci-free-tier.md |
| CI-A6 | 自動簽章 | 建置時自動取得／建立憑證與 profile | 已完成 | Codex | codex/release-ci-free-tier | API 真實建立與重用簽章；build 13／14 signed IPA、Apple 內測及通知已通過 | PR #12、#14 已合併；最新正式信未另確認收件匣 | 2026-10-03 | docs/testing/2026-10-03-ci-autosigning.md |
| CI-A7 | 備援與交付 | CI 備援告警驗收及獨立 PR 合併 | 已完成 | Codex | codex/release-ci-free-tier | 獨立 Google Monitoring 故障告警使用者已確認收到；CI 與產品分開交付 | PR #12、#14 已合併 master；66 項 Node 測試通過 | 2026-10-03 | docs/testing/2026-10-03-ci-autosigning.md |
| GIT-01 | 合併交付 | 建 PR 並合併 master | 進行中 | Codex | codex/roster-migration（PR #8） | PR #8 已開；独立 codex/roster-migration 分支，2 commits，最新 c20511c 移除午夜排程，已排除 CI/CD | PR 審查與合併；目前尚未回 master | 2026-10-03 | S6、S10 |
| UI-A1 | 介面改版（feat/ui-card-refresh） | 全 App 統一樣式、深色模式修正與設計規範 | 待驗收 | Claude Code | feat/ui-card-refresh（PR #7 已合併） | 已由 PR #7 合併 master（d2787c5，2026-09-29）：共用 SystemPageHeader／InfoBar、主題 token 頁首、暖色淺底、膠囊狀態、點名／表現卡、品格標籤；docs/design-guideline.md 與 ipad-ui skill 速查。check_design_system 通過（App 113、Widgetbook 26）；Web 僅目視淺色 1024×768 部分頁面 | iPad 實機驗收（Light／Dark、五尺寸）；後續小項拆到 UI-A2（PR #16）、UI-A3；學生詳情顯示文件 ID 仍待處理 | 2026-10-03 | S15 |
| UI-A2 | UI 巡檢待辦 4–6、10（生日） | 歷史表現頁樣式、生日欄位不彈鍵盤、死碼清理 | 待驗收 | Claude Code | chore/history-page-and-input-fixes（PR #16，未合併） | 歷史表現月份篩選改頁首欄位樣式、紀錄卡改 token；生日 `readOnly`；刪 query_page、button_showcase_page、domain/theme。analyze 無新增、test 113、check_design_system 通過；merge-tree 與進行中分支無新增衝突 | PR #16 審查與合併；未目視畫面（登入過期）及 iPad 實機；YbButton、每日表現重複 YbDropdownMenu 因其他分支使用中暫留 | 2026-10-03 | S15、[PR #16](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/16) |
| UI-A4 | 學生表單返回 | 未改免提示與共用離頁保護 | 待驗收 | Codex | codex/student-unsaved-exit（[PR #28](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/28)） | d17fe4b：學生與每日出席／表現共用SystemPage→YbLayout的busy／dirty／確認或自動保存／失敗留頁，學生頁移除重複分支。App238、Widgetbook64、gate通過；瀏覽器驗未改免寫、忙碌留頁、保存失敗及重試成功 | 使用者review與iPad驗收；未合併、未部署、未更新TestFlight；主題發布編輯器未接入 | 2026-10-06 | docs/testing/2026-10-06-student-unsaved-exit.md；PR #28 |
| UI-A3 | UI 巡檢待辦 10（游標） | 個人表現頁備註輸入游標跳回開頭 | 受阻 | Claude Code | 未開分支 | 原因已確認：`student_performance_main_section.dart` 每次 build 重建 TextEditingController；修法為每筆紀錄保留同一 controller 並於 dispose 釋放（本機驗證可編譯、測試通過後撤回） | 受阻：同檔案在 PR #8（codex/roster-migration）修改中，先修會衝突；PR #8 合併後再修並驗證 | 2026-10-03 | S15 |
| RIBBON-A1 | 黃絲帶等級 | 黃絲帶累積等級（升級門檻與等級名稱） | 未開始 | Claude Code | 未指定 | 僅提出概念：累積黃絲帶數量對應成長等級並在名冊／詳情顯示進度；尚無規則、設計或程式 | 受阻：待使用者決定幾條升一級與各等級名稱，之後再走 story workflow 規劃 | 2026-10-03 | S15 |
| TOOL-01 | 本次需求 | /dashboard 固定 ID 任務指令 | 已完成 | Claude Code | chore/task-dashboard（PR #10 已合併） | `/dashboard`（可加 active 或 ID）執行腳本後原樣顯示純文字分組清單；Codex 用 `$dashboard`；PR #10 已合併 master（b7174bf） | 無 | 2026-10-03 | S7 |
| FB-A0 | 北區回饋 11/06 | PR 模板與完工證明格式 | 待驗收 | Claude Code | fix/special-description-fields（[PR #45](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/45)；單獨的 PR #44 已關閉） | PR 模板、working doc、evidence 分支、CLAUDE.md 與 skill 流程規則，併入 FB-A2 的 PR | 使用者 review PR #45；合併後確認新 PR 自動帶出模板 | 2026-11-29 | [#31](https://github.com/e2755699/yellow_ribbon_study_growing_system/issues/31) |
| FB-A1 | 北區回饋 11/06 | 學生資料移除座右銘 | 待驗收 | Claude Code | feat/remove-student-motto（[PR #46](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/46)） | 表單與檢視頁不再顯示，存檔保留既有 motto；239 項測試通過；三尺寸改前／改後截圖 | 使用者 review PR #46；截圖為測試內渲染，模擬器／iPad 實機畫面待補 | 2026-11-29 | [#32](https://github.com/e2755699/yellow_ribbon_study_growing_system/issues/32) |
| FB-A2 | 北區回饋 11/06 | 特殊疾病／特殊學生說明欄 bug | 待驗收 | Claude Code | fix/special-description-fields（[PR #45](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/45)） | 恢復被註解的兩個說明欄；全部 239 項測試通過；三尺寸改前／改後截圖在 evidence 分支 | 使用者 review PR #45；iPad 實機與雙機同步待驗 | 2026-11-29 | [#33](https://github.com/e2755699/yellow_ribbon_study_growing_system/issues/33) |
| FB-A3 | 北區回饋 11/06 | 點名移除校車缺席選項 | 待驗收 | Claude Code | feat/remove-bus-absent（[PR #47](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/47)） | 一般紀錄不再列出，舊校車缺席紀錄仍顯示可改；240 項測試通過；三尺寸截圖 | 使用者 review PR #47；截圖為測試內渲染，模擬器／iPad 實機畫面待補 | 2026-11-29 | [#34](https://github.com/e2755699/yellow_ribbon_study_growing_system/issues/34) |
| FB-A4 | 北區回饋 11/06 | 請假原因改事假／病假／喪假／其他 | 待驗收 | Claude Code | feat/leave-reason-buttons（[PR #48](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/48)） | 沿用 leaveReason 字串，舊自由文字顯示為其他；241 項測試通過；三尺寸截圖 | 使用者 review PR #48；截圖為測試內渲染，模擬器／iPad 實機畫面待補 | 2026-11-29 | [#35](https://github.com/e2755699/yellow_ribbon_study_growing_system/issues/35) |
| FB-A5 | 北區回饋 11/06 | 每日表現隱藏上課表現 | 待驗收 | Claude Code | feat/hide-class-performance（[PR #49](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/49)） | 只藏上課表現，舊分數保留；歷史平均僅在有舊值時顯示；239 項測試通過；三尺寸截圖 | 使用者 review PR #49；截圖為測試內渲染，模擬器／iPad 實機畫面待補；⏸ 四科是否一併刪除待問北區 | 2026-11-29 | [#36](https://github.com/e2755699/yellow_ribbon_study_growing_system/issues/36) |
| FB-A6 | 北區回饋 11/06 | 每日表現新增是否完成作業 | 未開始 | Claude Code | 未指定 | 需新增欄位並改 rules 白名單；issue 已建 | 上線須先部署 rules 再發 App；⏸ 品格「完成作業」是否移除 | 2026-11-29 | [#37](https://github.com/e2755699/yellow_ribbon_study_growing_system/issues/37) |
| FB-A7 | 北區回饋 11/06 | 每日表現新增學習態度 1～5 | 未開始 | Claude Code | 未指定 | 需新增欄位並改 rules 白名單；issue 已建 | 上線須先部署 rules 再發 App | 2026-11-29 | [#38](https://github.com/e2755699/yellow_ribbon_study_growing_system/issues/38) |
| FB-A8 | 北區回饋 11/06 | 學生依年級、筆畫排序 | 未開始 | Claude Code | 未指定 | App 無年級欄位，預設由生日推算；筆畫用 Unihan；issue 已建 | ⏸ 是否改手動年級欄位 | 2026-11-29 | [#39](https://github.com/e2755699/yellow_ribbon_study_growing_system/issues/39) |
| FB-A9 | 北區回饋 11/06 | 學生名冊手動調整順序 | 未開始 | Claude Code | 未指定 | 需新增排序欄位並改 rules；issue 已建 | 依賴 FB-A8；上線須先部署 rules | 2026-11-29 | [#40](https://github.com/e2755699/yellow_ribbon_study_growing_system/issues/40) |
| FB-Q1 | 北區回饋 11/06 | 入班日期可修改（待確認） | 待確認 | 使用者（詢問北區） | 未指定 | App 已可在就讀異動修改入班日 | 問回報者在哪個畫面發現不能改、是否舊版 | 2026-11-29 | [#41](https://github.com/e2755699/yellow_ribbon_study_growing_system/issues/41) |
| FB-Q2 | 北區回饋 11/06 | 後台出席表格（待確認） | 待確認 | 使用者（詢問北區） | 未指定 | 月報後台 WEB-A1 已部署 | 問是否即月報後台、能否登入 | 2026-11-29 | [#42](https://github.com/e2755699/yellow_ribbon_study_growing_system/issues/42) |
| FB-Q3 | 北區回饋 11/06 | 成績登記新功能（待確認） | 待確認 | 使用者（詢問北區） | 未指定 | 目前手寫；照片顯示各科分數、含小數、各年級科目不同 | 問考試次數、各年級科目、用途 | 2026-11-29 | [#43](https://github.com/e2755699/yellow_ribbon_study_growing_system/issues/43) |

## 合併追蹤與舊 ID 對照

2026-10-03 依使用者指正，同一項改造只追蹤 **ROSTER-A2.1：移除 rosterCommand 並改為整批儲存**。以下舊 ID 保留歷史與查詢對照，不再計為獨立任務，需求未取消：

- `ROSTER-A2.2` → `ROSTER-A2.1`：最小資料結構與 Rules 原型。
- `ROSTER-A4.2` → `ROSTER-A2.1`：資料結構評估與整批儲存。
- `ROSTER-A4` → `ROSTER-A2.1`：原子提交、草稿恢復與緞帶一致性。
- `ROSTER-A4.1` → `ROSTER-A2.1`：儲存錯誤回饋；PR 工作樹尚有未提交改動。鍵盤與測試清理已修復，App 162 項測試通過；整批儲存及實機驗收仍未完成。

同一任務的階段：原型／成本與容量驗證 → 正式資料與 Rules 改造 → 整批儲存與錯誤回饋 → 回歸、遷移及停用函式驗收。既有原型文件與 sub-agent 成果沿用，不重開工作。雙 iPad 驗收 ROSTER-A3.1、放假處理 ROSTER-A5.1 仍保留原範圍。

## 證據定位

- S1：`codex/student-roster-integrity` worktree 的 `docs/testing/2026-10-02-student-roster-integrity.md`。目前位置 `C:/Users/USER/.codex/worktrees/student-roster-integrity/yellow_ribbon_study_growing_system`。同名主工作目錄文件较舊，請讀來源分支最新版；優先文件頂部 10/3 結果。
- S2：同一 worktree 的 `docs/release/testflight-20261003.md`；發布 App commit `a3960c478195ee102c45c499a5795b6ce55c3291`。
- S3：`C:/WorkSpace/yellow_ribbon_backups/2026-10-02-roster-cutover/verify.json`、`enabled.json`、`app-model-verification.json`。僅引用核對結果，不複製學生個資或完整備份。
- S4：同一 worktree 的 `docs/testing/2026-10-03-testflight-cicd.md`；CI 於本次整理期間已提交至原分支（包含 `a7f89be`、`3eef206`），後續是否有未提交變更需重新核對。2026-10-03 複核：分支 HEAD `b9d0aae`，文件頂部記錄 10:51 正式端到端驗收成功（build 12、webhook delivery SUCCEEDED、通知已收到），工作區無未提交變更；Google Monitoring 備援未做故障注入。原工作樹未被本次 PR 整理修改。
- S5：Codex 聊天 `01a0fa0c-6944-7b82-9f9f-1c351f59b684`（local）；查詢時以工具回傳的原始標題識別，使用精簡即時快照。
- S6：[PR #8](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/8)，2026-10-03 查核 OPEN，base master，head `codex/roster-migration`，單一 commit `784599f`。產品內容比對已發布快照一致；CI 路徑 diff 為空；4 項遷移＋3 項 policy 重跑通過。原分支與其 CI 提交保留，不能將 PR 已開誤記為已合併。
- S7：`AGENTS.md`、`.claude/commands/dashboard.md`、`.claude/skills/yellow-ribbon-dashboard/SKILL.md`、本索引，以及個人 Codex 技能入口 `C:/Users/USER/.codex/skills/dashboard/SKILL.md`、`yellow-ribbon-dashboard/SKILL.md`。2026-10-03 複驗：Claude Code session 技能清單含 `dashboard`；`codex exec -m gpt-5.5 --sandbox read-only '$dashboard TOOL-01'` 回報載入 `~/.codex/skills/dashboard/SKILL.md` 並輸出單項表格（預設模型 gpt-6-astra 需更新 Codex 0.133 才能用，與技能無關）；Codex 0.133 執行檔查無自訂 prompts 目錄載入，原生 slash 選單無法由專案擴充。`tool/show_task_dashboard.ps1` 原為無 BOM UTF-8，在 Windows PowerShell 5.1 解析失敗，已加 BOM 及 UTF-8 輸出；全部（15）、`-Active`（13）、`-TaskId TOOL-01`、未知 ID 錯誤四種情境實跑通過。

- S8：本聊天 2026-10-03 使用者釐清：整批提交須原子成功／失敗；保存評分與緞帶必須一致；先保存應透過訂閱同步其他 iPad；反對未說明成本就新增 Cloud Functions。錯誤提示在 `codex/roster-migration` 工作樹尚未提交，原 PR 不含這批修改。整批與替代架構尚未實作，不能說已修好。

- S9：[ROSTER-A3.1 雙 iPad 同步驗收案例](testing/2026-10-03-two-ipad-sync-acceptance.md)。2026-10-03 依使用者要求新增 10 個案例；全部未測。是 ROSTER-A3 的驗收子任務，不重複登錄實作工作。

- S10：`codex/roster-migration` 的 `docs/testing/2026-10-03-remove-membership-schedule.md`。記錄午夜排程的正式刪除、三項資源 404、rosterCommand 保留與後端回歸證據；其他 Functions 依賴仍未完成。

- S11：[知識庫索引](knowledge-base/README.md)、[每日名冊與出席流程](knowledge-base/daily-attendance.md) 及 `AGENTS.md`。2026-10-03 依使用者「建立知識庫」指示建立，內容以本聊天確認及 c20511c 程式來源為依據。

- S12：[ROSTER-A5.1 放假日與出席統計處理](testing/2026-10-03-holiday-attendance.md)。依使用者要求先建立任務，包含 8 個尚未執行的案例；未實作，不將缺少放假流程等同於已證實自動產生缺席。

## 維護規則

本檔只在 `origin/master` 上維護：`bash tool/task_dashboard.sh pull` → 編輯草稿 → `bash tool/task_dashboard.sh publish "docs(tasks): …"`。`負責` 填處理的 agent（Claude Code／Codex）或人；`分支` 填正在處理的分支或 PR，尚未開工寫「未指定」。


ID 不改、不重用；完成與取消的任務保留。新增同名 A1/A2 時加功能前綴。已完成表示該列範圍與驗收均完成，不代表已合併或全專案完成。發現新增證據才更新相關列，並記錄核對日期及來源；查詢本身不啟動任務。

- S13：`codex/student-roster-integrity` 工作樹的 `docs/testing/2026-10-03-ci-no-runner-wait.md`；使用者要求每項改動先建立固定任務，CI-A4 優先。

- S15：Claude Code 聊天（2026-09-25～10-03，UI 巡檢與改版）。巡檢報告與修正進度：`docs/testing/2026-09-26-ui-design-audit.md`；視覺規範：`docs/design-guideline.md`；合併證據：[PR #7](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/7)（merge `d2787c5`）。TestFlight 預覽 1.0.0 (7)／(8) 已由後續 1.0.1 版號取代。RIBBON-A1 依使用者「先開 task 記錄」建立，未實作。

- S14：[PR #11](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/11)（2026-10-03 06:13 UTC 合併，merge commit `4a0036a`），取代已關閉的 [PR #3](https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/3)。用 Flutter 3.47.5 跑 `flutter analyze` 無問題，引用的六個資產都存在；原生截圖沒有重跑。`fix/ipad-screenshot-asset-wait` 分支已刪除。

| WEB-A1 | 月報後台 | 網站瀏覽月出席報表與範本式 PDF 下載 | 已部署／待驗收 | Codex | codex/monthly-attendance-admin／PR #30／25c0f4a | Firebase Hosting 直接 Email 登入；移除 provenance 排除與問號，保留 526 筆真實點名；指定測試學生清理完成；PDF／Excel 六欄群組表頭與單頁格線已核對；App250／Widgetbook72／gate 通過；線上 reload 與下載通過，修正入口快取 | 正式帳號、社會局抬頭／年級與 iPad 待驗；未合併 master、未更新 TestFlight | 2026-11-05 | docs/testing/2026-11-04-monthly-attendance-admin.md；https://yellow-ribbon-growing-admin.web.app/；https://github.com/e2755699/yellow_ribbon_study_growing_system/pull/30 |


