# 黃絲帶專案知識庫

- [後端搬遷追蹤](backend-migrations.md)：MIG-A1 協會接手 Firebase、MIG-A2 Drive 附件、MIG-A3 Supabase 規劃；對話來源、現況與待確認事項。
- [名冊資料模型](roster-data-model.md)：PR #8 拿掉 Cloud Function 後，新增的資料庫欄位、每個操作寫入哪些文件、舊資料的回填方式；年級與筆畫排序、每個據點的學生手動順序（FB-A9）。

保存已確認的規則、架構及操作方式。交付時主動維護，並區分目前實作、實測證據與待完成項目。

- [月出席報表後台](monthly-attendance-admin.md)：WEB-A1 獨立網站入口、即時查詢、橫式 PDF、符號／暫計口徑與待核對界線。
- [後台學生概況](admin-student-overview.md)：WEB-A2 後台首頁 dashboard 的計算規則、15 分鐘更新例外、明細篩選（含 FB-A8 年級）與待接的學期。
- [後台一句話開報表](admin-ai-report-query.md)：WEB-A3 用 Firebase AI Logic 把問題翻成明細報表篩選；送出內容、隱私、模型與開通紀錄。
- [後台 AI 報表（GenUI／A2UI）](admin-genui-report.md)：WEB-A4 AI 用後台元件組報表頁；genui 改用 a2ui 套件、後台拆成 `admin_web/`、送出內容與資料讀取。

- [教學與 Skill Dashboard](../skill-dashboard.md)：教學／skill 固定 ID、用途、分享方式及 master／PR／草稿狀態。

- [即時訂閱架構與生命週期](../best_practices/realtime_subscription_overview.md)：團隊分享總覽，對照主題 Store 與 PR #8 業務 Cubit、快取、草稿及交易；DOC-02。
- [專案架構總覽](architecture.md)：App 殼層、功能模組、Repository、Firebase 與開發支援五層，附互動架構圖與已知缺口。
- [每日名冊與出席](daily-attendance.md)：名冊來源、課次與放假、整批儲存、指定據點限制及尚未正式切換的界線。
- [Cubit 訂閱改造](cubit-stream-subscription.md)：Future → Stream 的 diff 理由、生命週期、測試及跨專案可分享 skill。
- [主題系統訂閱架構](../best_practices/realtime_subscription_architecture.md)：共用 Store、Auth／Firestore 訂閱、生命週期及 Editor 草稿隔離；保留歷史快照與待辦界線。
- [TestFlight 全自動發布](release-automation.md)：技術分工、操作入口、成本及驗收界線。
- [後台網站 CI/CD](admin-ci.md)：CI-A13 PR 檢查、合併 master 自動部署後台 Hosting、線上核對與 issue 通知；部署憑證與輪替。
- [任務總覽](../task-dashboard.md)：固定任務 ID 與最新狀態；依 origin/master 看板流程更新。
- [可重用發布 skill](../../.claude/skills/automate-release-ci/SKILL.md)：repository 版本為團隊可攜副本；更新時同步本機已安裝版本，避免漂移。

其他業務知識仍在各任務整理中，本索引僅列本次已納入版本控制的主題。維護時讀取所在分支的文件及相關實作；未合併工作的共用草稿查主 checkout，不覆蓋其他任務的內容。
