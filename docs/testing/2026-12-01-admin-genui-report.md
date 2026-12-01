# WEB-A4 後台 GenUI：AI 組報表頁

> Working doc。隨討論即時更新，作為 session 之間接續的依據。
> 規格與驗收條件以 GitHub issue 為準；本檔記錄需求原話、決定、資料設計與接續狀態。

## 🚀 接續備忘（下次打開先看這）

- **上次停在**：2026-12-01 A1（拆出 `admin_web/`）、B1（區塊與資料來源）、C1（A2UI 目錄、對話、AI 報表頁）完成；本機真實 Gemini 走過 T1、T3、T4 與開啟完整報表。待 PR、合併；部署須使用者同意。
- **下次先做**：PR 合併 → 使用者同意後部署（`bash tool/build_admin_site.sh` 後 `firebase deploy --only hosting --config firebase.admin.json`）。
- **在等**：使用者同意部署；正式帳號與 iPad Safari 驗收。

| 用途 | 路徑 |
| --- | --- |
| Branch | `feat/admin-genui`（自 master `3595a5a`） |
| 看板 | WEB-A4 |
| 上一步 | WEB-A3 一句話開報表（`docs/testing/2026-12-01-admin-ai-report-query.md`） |

## 需求原話

> https://docs.flutter.dev/ai/genui
> 嘿我想要在後台裝這個讓用戶直接透過AI抓他想要的報表你覺得做得到嗎？？

WEB-A3 完成後，使用者對「GenUI 是 alpha」的回覆：

> 沒差吧本來就是beta

部署 WEB-A3 後：

> 開始做 GenUI

## 範圍

- ✅ 使用者用一句話描述想看的報表，AI 用後台的正式元件組出一頁報表（摘要數字、趨勢圖、請假比例、各據點比較、明細表、開啟完整報表、說明文字），可接著追問修改。
- ✅ 每個區塊的數字由後台在本機以既有規則計算；AI 只決定版面與參數，看不到任何數字或學生資料。
- ✅ 為了不讓 genui 的原生外掛進入 iPad App，後台拆成獨立 Flutter 專案 `admin_web/`。
- ❌ AI 讀數字寫摘要（要送資料給 AI，需先升級 Blaze，另議）。
- ❌ App Check、iPad App 版本。

## 決定（2026-12-01，使用者要求技術問題自行處理）

| ID | 題目 | 決定 |
| --- | --- | --- |
| G1 | 入口 | 首頁「用一句話找報表」改為開啟「AI 報表」頁：顯示 AI 組出的報表頁，頁內可接著問；之前的問題保留可切回。WEB-A3 的「直接開明細頁」由此取代，明細頁改從 AI 報表的「開啟完整報表」或首頁卡片進入 |
| G2 | 資料與隱私 | 同 WEB-A3：只送問題文字（姓名先遮蔽）、今天日期、據點／學校／年級名稱與報表分類。區塊參數回來後用 `ReportQueryParser` 核對（對不到的忽略、未來日期改本期），再以 `StudentOverviewService` 在本機計算 |
| G0 | 套件 | **改用 `a2ui_flutter` 0.5.0＋`a2ui_core` 0.9.0＋`a2ui_agent` 0.5.0**：`pub get` 顯示 genui 0.10.4 已停止維護、由 a2ui_flutter 取代（2026-11-23 發布，需 Flutter 3.47／Dart 3.13，與本專案相同）。A2UI 協定 v1.0；`a2ui_agent` 產生提示詞並解析回覆，`a2ui_core` 處理訊息，`a2ui_flutter` 繪製 |
| G3 | 隔離原生外掛 | a2ui_flutter 會帶入 video_player 原生外掛（genui 另有 audioplayers）。後台改為 `admin_web/` 獨立專案（以 path 依賴主程式，同 `widgetbook_gallery`），主程式 `pubspec.yaml` 不變；建置輸出仍到 `build/admin-web`，Hosting 設定不變 |
| G4 | 目錄 | catalogId `yellow-ribbon-admin`：`ReportPage`（根）、`MetricTile`、`AttendanceTrend`、`LeaveShare`、`SiteComparison`、`ReportTable`、`OpenReport`、`Note`。不提供 genui 基本元件（按鈕、輸入框、影音），畫面只用 SystemTheme 正式元件 |
| G5 | 傳輸 | Firebase AI Logic REST（同 WEB-A3）；請求 JSON 以 ASCII 跳脫中文（2026-12-01 實測：大型中文請求偶發 Google 前端 HTML 400，跳脫後穩定）；HTML 400／5xx 重試一次；保留對話歷程讓追問有上下文 |
| G6 | 模型 | `gemini-3.5-flash-lite`（實測約 3 秒、提示詞約 6 千 tokens）；可用 `YR_AI_MODEL` 換 |
| G7 | 失敗 | AI 失敗或回不出報表頁：AI 報表頁顯示「AI 暫時無法使用」與重試，首頁不受影響；個別區塊參數錯誤只影響該區塊 |
| G8 | 資料讀取 | AI 報表的區塊依期間共用一次讀取（同期間只讀一次），不訂閱即時更新；頁面上提供「重新整理」 |

## 可行性驗證（2026-12-01）

- `genui` 0.10.4 可與主程式一起解析相依（Dart 3.13.4／Flutter 3.47.5），但已停止維護；改驗 a2ui 套件：自訂目錄＋`A2uiGenerator`（DirectJson 格式）提示詞約 15k 字元，flash-lite 約 2 秒回出 `createSurface`（ReportPage＋MetricTile＋ReportTable），`parseResponse`＋`MessageProcessor` 建立 1 個 surface 並以 `A2uiSurface` 繪製，提示詞約 3.5 千 tokens。
- 以下為 genui 時的紀錄：
- 以 `PromptBuilder.chat` 產生的提示詞（約 24k 字元）＋問句「東區上個月的出席率，還有請病假的學生有哪些」，flash-lite 約 3 秒回出 `createSurface`＋`updateComponents`：`ReportPage` 下 4 張 `MetricTile`（東區、2026-11）與請假 `ReportTable`（病假）；`A2uiTransportAdapter`＋`SurfaceController` 解析出 1 個 surface、無錯誤。

## 驗收情境

| # | 情境 | 預期 |
| --- | --- | --- |
| T1 | 「東區上個月的出席率，還有請病假的學生有哪些」 | 東區 11 月的摘要數字＋病假明細 |
| T2 | 「比較各據點這個月的出席」 | 各據點比較區塊 |
| T3 | 追問「改成上週」 | 新的一頁改為上週，前一頁可切回 |
| T4 | 做不到（「誰數學最好」） | 頁面以說明文字回覆做不到與可改問的例子 |
| T5 | 送出內容 | 不含學生名單、紀錄與姓名；中文以 ASCII 跳脫 |
| T6 | 區塊參數錯誤（不存在據點、未來日期、未知指標） | 忽略或改本期，該區塊不當機 |
| T7 | AI 失敗、格式錯 | 顯示 AI 暫時無法使用與重試 |
| T8 | 區塊數字 | 與首頁／明細頁同條件的數字一致 |
| T9 | 1194×834、834×1194、507×768，Light／Dark | 不溢出 |
| T10 | iPad App | 主程式 pubspec 與 iOS 設定不變，根目錄測試全過 |

## 實作（2026-12-01）

- A1：`lib/admin_main.dart` 移到 `admin_web/lib/main.dart`（import 改 package、字型資產加套件前綴）；`admin_web/pubspec.yaml` 加 a2ui 套件；`tool/build_admin_site.ps1` 改在 admin_web 建置，新增 `tool/build_admin_site.sh`。主程式 `pubspec.yaml`／iOS／Android 不變（T10）。
- B1：`AiReportBlock`、`OverviewReportSource`、`GeminiClient`；正式元件 `AiReportPageLayout`、`AiReportBlockView`、`AiReportView`；首頁摘要數字、明細表、據點列抽成公開元件共用。
- C1：A2UI 目錄 8 個元件（選項依帳號動態產生）、`AiReportSession`（DirectJson 格式、surfaceId 由 App 遞增、保留 6 輪）、`AiReportPage`。首頁問句改開 AI 報表頁；WEB-A3 的 `GeminiReportQueryInterpreter`／`ReportAskCubit` 移除。

## 實測證據（2026-12-01）

- 本機 Web `?demo=1`（合成資料）＋真實 `gemini-3.5-flash-lite`：
  - T1「東區上個月請病假的學生」→ 約 3 秒：請假人次 15（較上月 -7）、請假類別比例、請假紀錄（病假 4 筆）、開啟完整報表。
  - T3 追問「改成上週」→ 新報表「東區上週病假學生明細」，膠囊可切回第一份。
  - T4「誰數學最好」→ Note 說明無法查詢成績並建議改問。
  - 開啟完整報表 → 請假報表・2026 年 11 月・示範東區據點・病假，頁首「從 AI 報表開啟」。
- 自動測試：`test/ai_report_test.dart`（client 請求格式與重試、區塊參數、資料來源共用讀取與數字一致、元件）、`admin_web/test/ai_report_session_test.dart`（對話、遮蔽、追問歷程、做不到、失敗重試、頁面繪製）、`student_overview_test.dart` 的 AI 報表三尺寸明暗截圖。

## 變更紀錄

- 2026-12-01：使用者「開始做 GenUI」。完成可行性驗證，決定 G1～G8。
- 2026-12-01：發現 genui 已停止維護，改用其後繼 a2ui_flutter／a2ui_core／a2ui_agent（G0），重新驗證可行。
- 2026-12-01：完成 A1、B1、C1 與本機真實 Gemini 驗證。
- 2026-12-01：使用者同意部署，自 master `342493c` 部署。線上示範模式問「今年誰最需要關注」顯示「AI 這次沒有組出報表」：Gemini 偶爾用連字號元件 id（`tile-absent`），A2UI v1.0 拒絕。修正：提示詞規則、解析前修正 id、失敗自動再問一次；本機真實 Gemini 4 種問句 ×3 次全部成功。
