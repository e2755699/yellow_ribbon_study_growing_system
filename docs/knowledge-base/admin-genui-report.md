# 後台 AI 報表：GenUI／A2UI（WEB-A4）

最後核對：2026-12-01。需求、決定與驗收見 [working doc](../testing/2026-12-01-admin-genui-report.md) 與 [issue #67](https://github.com/e2755699/yellow_ribbon_study_growing_system/issues/67)。前一步「一句話開報表」見 [WEB-A3](admin-ai-report-query.md)。

## 使用者確認的方向

- 使用者想在後台裝 Flutter GenUI，讓用戶直接透過 AI 抓想要的報表；GenUI 是 alpha 也沒關係（「沒差吧本來就是beta」），並指示「開始做 GenUI」。
- 技術選擇由我自行決定（使用者 2026-12-01：技術問題不要丟回給他）。

## 套件：genui 已停止維護，改用 A2UI

- `genui` 0.10.4 在 pub.dev 標示停止維護、由 `a2ui_flutter` 取代。改用同一專案的後繼：`a2ui_core` 0.9.0（處理 A2UI 訊息與 surface 狀態）、`a2ui_flutter` 0.5.0（繪製）、`a2ui_agent` 0.5.0（產生提示詞、解析模型回覆）。A2UI 協定 v1.0。需要 Flutter 3.47／Dart 3.13，與本專案相同。
- `a2ui_flutter` 依賴 `video_player`（原生外掛）。為了不讓它進入 iPad App，**後台拆成獨立 Flutter 專案 `admin_web/`**，以 path 依賴主程式；主程式 `pubspec.yaml` 與 iOS 設定不變。`admin_web/pubspec.lock` 以主程式的 lock 為起點解析，避免同一套件在兩邊版本不同（2026-12-01 曾因 `image` 4.11 與 `archive` 不相容而無法編譯）。

## 行為

- 首頁「用一句話找報表」送出後開啟「AI 報表」頁。AI 用後台的正式元件組出一頁：摘要數字（`MetricTile`）、出席趨勢（`AttendanceTrend`）、請假比例（`LeaveShare`）、各據點比較（`SiteComparison`）、名單（`ReportTable`）、開啟完整報表（`OpenReport`）、說明文字（`Note`），根元件 `ReportPage`。
- 可接著問（例如「改成上週」「只看病假」）：AI 沿用上一份報表、建立新的 surface；之前的問題以膠囊列出，可切回。對話保留最近 6 輪。
- 報表回答不了的問題，AI 以 `Note` 說明原因與可改問的例子。AI 失敗或回不出報表時顯示說明與重試；首頁不受影響。
- 每個區塊旁標示計算條件（期間・地區・學校・年級・分類），讓使用者核對。「開啟完整報表」帶入條件開既有明細頁，頁首顯示「從 AI 報表開啟」。
- 資料讀取：`OverviewReportSource` 同一期間只讀一次（多個區塊共用）、學生主檔只讀一次，計算沿用 `StudentOverviewService.build`，與首頁、明細頁同條件數字一致；不訂閱即時更新，頁面「重新整理」重讀。

## 送給 AI 的內容（同 WEB-A3）

- 問題文字（學生姓名先在瀏覽器內換成「某位學生」）、今天日期、授權據點／學校／年級名稱、報表分類、A2UI 格式與目錄說明（約 3.5 千 tokens）。
- **不送**學生名單、出缺勤或表現紀錄、任何統計數字。AI 給的區塊參數回來後用 `ReportQueryParser` 核對：對不到的條件忽略、未來的期間改成今天所在那期、分類可用鍵值或顯示名稱。
- surfaceId 由 App 指定並遞增（`report-N`），追問或重試不會撞到已建立的 surface。
- 元件 id 必須是 UAX #31 識別字（字母、數字、底線）。2026-12-01 部署後線上實測 Gemini 偶爾寫 `tile-absent` 這類連字號 id，整份回覆被拒（「今年誰最需要關注」本機重現 3 次失敗 1 次）。現在：提示詞要求只用底線；解析前 `normalizeComponentIds`（`admin_web/lib/ai_report/a2ui_reply.dart`）把不合法 id 改成底線並更新參照；仍組不出報表時自動再問一次（新的 surfaceId）。修正後 4 種問句各 3 次共 12 次全部成功。

## 技術

| 位置 | 內容 |
| --- | --- |
| `lib/admin/gemini_client.dart` | 通用 Gemini 呼叫：系統提示＋對話歷程；JSON 以 ASCII 跳脫中文；Google 前端的 HTML 400、5xx、429 重試一次 |
| `lib/domain/model/roster/ai_report.dart` | 區塊種類、指標、由 AI 屬性建立區塊、簽章（重建時不重算） |
| `lib/domain/service/overview_report_source.dart` | 區塊資料來源與快取 |
| `lib/main/components/overview/ai_report_blocks.dart` | 正式元件 `AiReportScope`、`AiReportPageLayout`、`AiReportBlockView` |
| `lib/main/components/overview/ai_report_view.dart` | 正式元件 `AiReportView`（頁面框架、追問、歷史、處理中／失敗） |
| `admin_web/lib/ai_report/report_catalog.dart` | A2UI 目錄：元件 schema（選項依帳號據點／學校／年級動態產生）與 builder |
| `admin_web/lib/ai_report/ai_report_session.dart` | 對話：提示詞（角色規則＋`A2uiGenerator.promptSnippet`，DirectJson 格式）、解析、建立 surface |
| `admin_web/lib/ai_report/ai_report_page.dart` | 頁面：`A2uiSurface` 包在 `AiReportScope` 之下 |

- 首頁元件、明細表與據點列抽成公開的 `overviewMetricTiles`、`OverviewReportData`、`OverviewSiteRateRow` 供 AI 區塊共用。
- 建置：`bash tool/build_admin_site.sh`（Mac）或 `tool/build_admin_site.ps1`（Windows），在 `admin_web` 內建置，輸出仍為 `build/admin-web`；`firebase.admin.json` 不變。合併到 master 後由 CI 自動部署（[後台網站 CI/CD](admin-ci.md)）。

## 實測（2026-12-01，本機 `?demo=1` 合成資料、真實 Gemini `gemini-3.5-flash-lite`）

- 「東區上個月請病假的學生」→ 約 3 秒組出：請假人次（15，較上月 -7）、請假類別比例、請假紀錄（病假 4 筆）、開啟完整報表。
- 追問「改成上週」→ 新報表「東區上週病假學生明細」，可切回前一份。
- 「誰數學最好」→ `Note` 說明無法查詢成績並建議改問。
- 「開啟完整報表」→ 請假報表・2026 年 11 月・示範東區據點・病假。

## 尚未完成

- App Check、AI 讀數字寫摘要（需先升級 Blaze）。
- 正式帳號、真實資料與 iPad Safari 尚未驗收；部署須使用者同意。
