# 後台「一句話開報表」AI（WEB-A3）

最後核對：2026-12-01。需求原話、決定與驗收對照見 [working doc](../testing/2026-12-01-admin-ai-report-query.md)。本篇記錄已確認的規則、目前實作與操作方式。

> **WEB-A4 起的變更**：首頁問句不再直接開明細頁，改開 [AI 報表](admin-genui-report.md)（AI 用 A2UI 組出一頁報表）。本篇的送出內容、隱私、模型、開通紀錄與 `ReportQueryParser` 核對規則仍適用；`GeminiReportQueryInterpreter`／`ReportAskCubit` 已移除，改用通用的 `GeminiClient`（`lib/admin/gemini_client.dart`）。

2026-12-01 經使用者同意，自 master `55b2df2`（含 PR #62）部署到 Hosting `yellow-ribbon-growing-admin`；線上示範模式以真實 Gemini 問「這週有誰連續缺課」核對正常。

## 使用者確認的方向（2026-12-01）

- 使用者看過 Flutter GenUI 文件，想讓後台使用者「直接透過 AI 抓想要的報表」。評估後分兩步：**第一步「一句話開報表」**（本篇），第二步再用 GenUI 讓 AI 組畫面。使用者回覆「先做 demo」，並表示 GenUI 是 alpha 也沒關係。
- 使用者要求由我代為開通 Firebase AI Logic（「你幫我開不行嗎」）。
- 學生資料隱私：Gemini 免費額度的內容可能被 Google 用於改善產品；開啟計費（Blaze）後不會。本功能設計成**不送學生資料**，所以維持免費方案。之後若要讓 AI 讀數字寫摘要，建議先升級 Blaze（帳單帳戶由使用者處理）。

## 行為

- 首頁學生概況頁首下方有「用一句話找報表」輸入列，附 3 個範例問句（點了直接問）。
- AI 只把問題翻成既有明細報表的篩選：報表種類（出席／請假／重點關注／缺勤警報）、期間（日／週／月／年＋哪一期）、地區（據點）、學校、年級、分類。翻好直接開對應明細頁，上方顯示原問句與「AI 理解成」的條件，篩選照常可改。
- 報表回答不了的問題（例如成績）留在首頁，顯示 AI 給的原因與可改問的例子。AI 無法使用時顯示「AI 暫時無法使用，請改用下方卡片的『查看報表』」，dashboard 不受影響。
- 資料仍由後台以登入者權限讀取，AI 不讀、不改任何資料。示範模式（`?demo=1`）同樣可用。

## 送給 AI 的內容

| 送出 | 不送 |
| --- | --- |
| 問題文字（學生姓名先在瀏覽器內換成「某位學生」） | 學生名單、出缺勤紀錄、表現紀錄 |
| 今天日期與星期 | 學生學校、年級等個人對應 |
| 授權據點名稱、學校名稱、年級名稱（作為可選清單） | 帳號、權限 |
| 各報表的分類鍵值 | |

AI 回覆以 JSON schema 限制：據點、學校、年級只能從清單挑。回來後在本機再核對一次（`ReportQueryParser`）：對不到的條件忽略，無法解析的日期用今天，晚於今天的期間改成今天所在那期，不認得的報表種類視為服務異常。

## 技術與設定

- 端點：Firebase AI Logic 的 Gemini Developer API，`POST https://firebasevertexai.googleapis.com/v1beta/projects/{projectId}/models/{model}:generateContent`，以 Firebase Web API key（`x-goog-api-key`）呼叫；登入時附 `Authorization: Firebase <ID token>`。
- 實作：`lib/admin/gemini_report_query_interpreter.dart`（只用純 Dart 的 `http`）。不加 `firebase_ai`：最新版需要 `firebase_core` 5（本專案 3.15.2），且會把原生外掛帶進 iPad App 共用的 pubspec。
- 模型：預設 `gemini-3.5-flash-lite`，可用 `--dart-define=YR_AI_MODEL=<model>` 換。2026-12-01 實測：`gemini-2.5-flash` 已不開放新專案；`gemini-3.8-flash` 多次回「需求量大」；flash-lite 約 1.5 秒回覆。
- 請求的 Content-Type 必須帶 `charset=utf-8`、本文用 UTF-8 bytes；在 macOS 預設 locale 的 shell 用 `curl -d` 直接塞中文會被 Google 前端回 HTML 400，那是測試方式問題，不是 API 問題。
- 分層：`ReportQueryKind`／`ReportQueryParser`／`ReportQueryInterpreter` 介面在 `lib/domain/model/roster/report_query.dart`（不依賴 Firebase）；`ReportAskCubit` 在 `lib/domain/bloc/report_ask_cubit/`；正式元件 `OverviewAskBar`、`OverviewAiQueryBanner` 在 `lib/main/components/overview/overview_ask_bar.dart`，Widgetbook 有對應案例。分類鍵值與明細頁分類膠囊由測試核對一致。

## 開通紀錄（yellow-ribbon-growing-prod）

- 2026-12-01 依使用者要求，用本機 Firebase CLI（15.37.0）開通：
  1. `firebase experiments:enable ailogic`
  2. `firebase ailogic:providers:enable gemini-developer-api --project yellow-ribbon-growing-prod`（啟用 `firebasevertexai.googleapis.com` 與 `generativelanguage.googleapis.com`）
  3. `firebase init ailogic --project yellow-ribbon-growing-prod --interactive`，選 Web App `YellowRibbon Web`，建立 AI Logic 設定（未完成這步會回 `genai config not found`）。CLI 偵測到 AI agent 會強制非互動模式，需加 `--interactive`。
- 目前設定：`security.auth-only=false`（示範模式未登入也要能用）、`template-only=false`、監控關閉。方案仍是 Spark（免費）。

## 尚未完成

- App Check 未開：公開的 Web API key 可被他人拿來呼叫，最壞是免費額度用完、AI 暫停。正式推廣前要加（需 reCAPTCHA 設定）。
- 第二步 GenUI（AI 組畫面）未做。
- 正式帳號、真實資料與 iPad Safari 尚未驗收。
