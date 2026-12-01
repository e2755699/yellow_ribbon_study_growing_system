# WEB-A3 後台「一句話開報表」AI demo

> Working doc。隨討論即時更新，作為 session 之間接續的依據。
> 規格與驗收條件以 GitHub issue 為準；本檔記錄需求原話、決定、資料設計與接續狀態。

## 🚀 接續備忘（下次打開先看這）

- **上次停在**：2026-12-01 PR #62 已合併，經使用者同意自 master `55b2df2` 部署 Hosting；線上示範模式真實 Gemini 核對正常。
- **下次先做**：第二步 GenUI（使用者已表示 alpha 沒關係）。
- **在等**：正式帳號與 iPad Safari 驗收。
- **今天就能做**：GenUI 規劃（先確認能否把後台拆成獨立 Flutter 專案，避免影音外掛進入 iPad App；本機已有 Xcode 27.2 可驗證 iOS 建置）。

| 用途 | 路徑 |
| --- | --- |
| Branch | `feat/admin-ai-report-query`（自 master `b183fb9`） |
| 看板 | WEB-A3 |
| 首頁／明細 | `lib/admin_main.dart`、`lib/main/components/overview/` |
| 既有計算 | `lib/domain/service/student_overview_service.dart`、`lib/domain/bloc/student_overview_cubit/` |

## 需求原話

> https://docs.flutter.dev/ai/genui
> 嘿我想要在後台裝這個讓用戶直接透過AI抓他想要的報表你覺得做得到嗎？？

評估後建議分兩步：先做「一句話開報表」（AI 只把問題翻成現有明細報表的篩選），GenUI 等穩定後再做。使用者回覆：

> 先做 demo

## 範圍

- ✅ 學生概況首頁加一列「用一句話找報表」，AI 把問題翻成：報表種類、期間（日／週／月／年＋哪一期）、地區（據點）、學校、分類，直接開啟既有明細報表並帶入篩選。
- ✅ 明細頁顯示「AI 理解成：…」，使用者可再手動調整篩選。
- ✅ 問不到的問題（成績、個別學生、家長聯絡等）回覆做不到的原因與範例。
- ✅ 年級篩選接上 FB-A8（使用者：技術問題應自行處理，不該丟回給他）。
- ✅ 修正缺勤警報跨期間歸零（同上；否則 demo 範例「這週有誰連續缺課」查無資料）。
- ❌ GenUI／AI 自行組畫面：第二步，接著做（使用者：「沒差吧本來就是beta」）。
- ❌ AI 解讀數字、寫摘要：需要把資料送給 AI；免費方案的內容可能被 Google 用於改善產品，建議先升級 Blaze（使用者帳單帳戶）。
- ❌ App Check（正式推廣前再加）；iPad App 不加此功能。

## 決定（2026-12-01，使用者「先做 demo」後採預設，交付時列出）

| ID | 題目 | 決定 | 狀態 |
| --- | --- | --- | --- |
| D1 | 入口 | 首頁學生概況頁首下方一列問句輸入，附 3 個範例問句（點了直接問）；送出後開對應明細頁 | ✅ 預設 |
| D2 | AI 負責什麼 | 只把問題翻成既有篩選；資料仍由後台在登入者權限下查詢、用既有元件呈現。AI 不讀、不改任何資料 | ✅ 預設 |
| D3 | 送給 AI 的內容 | 問題文字（學生姓名先在本機換成「某位學生」）、今天日期、授權據點名稱、學校名稱、各報表分類清單。**不送學生名單、出缺勤或表現紀錄** | ✅ 預設 |
| D4 | 技術 | Firebase AI Logic（Gemini Developer API）的 REST 端點 `firebasevertexai.googleapis.com/v1beta/projects/{project}/models/{model}:generateContent`，用 `http`（純 Dart）呼叫並要求 JSON schema 回覆。不加 `firebase_ai`／`genui`：前者需要 `firebase_core` 5（本專案 3.15.2），兩者都會把原生外掛帶進共用 pubspec 的 iPad App。模型實測後改為 `gemini-3.5-flash-lite`（2.5 已不開放新專案、3.8 flash 常回需求量大），可用 `--dart-define=YR_AI_MODEL=` 換 | ✅ 2026-12-01 實測 |
| D5 | 結果呈現 | 明細頁上方顯示原問句與「AI 理解成：報表・期間・地區・學校・分類」；篩選照常可改 | ✅ 預設 |
| D6 | 失敗 | AI 未開通、網路錯誤、逾時（20 秒）、回覆格式錯：首頁顯示「AI 暫時無法使用」並提示改用卡片的查看報表；dashboard 不受影響。AI 回傳不存在的據點／學校／分類就忽略該條件，未來的期間改成本期 | ✅ 預設 |
| D7 | 示範模式 | `?demo=1` 也能用（只送問題文字與示範據點名稱） | ✅ 預設 |
| D8 | 費用與濫用 | prod 為 Spark 免費方案，沒有計費；被濫用最多是免費額度用完、AI 暫停。正式推廣前加 App Check | ✅ 已告知使用者 |
| D9 | 開通方式 | 使用者：「你幫我開不行嗎」。以 Firebase CLI 開通 Gemini Developer API provider 並 `init ailogic` 綁 Web App（步驟見知識庫） | ✅ 2026-12-01 |
| D10 | 隱私 | 使用者問「google沒保護這塊？」：免費額度內容可能被用於改善產品、可能有人工審查；付費（Blaze）不會。本功能不送學生資料，維持免費；摘要功能前先升級 Blaze | ✅ 已說明 |
| D11 | 年級與警報 | 年級篩選接 FB-A8；缺勤警報往前回看 31 天，跨期間持續的連續缺勤照算 | ✅ 自行處理 |

## 資料與狀態設計

```
首頁問句列 → ReportAskCubit.ask(question)
  → ReportQueryInterpreter（介面，domain 不依賴 Firebase）
      ├ GeminiReportQueryInterpreter：遮蔽姓名 → REST → JSON → 驗證與對應
      └ 測試／Widgetbook：固定回覆的假翻譯器
  → ReportAskState（idle／asking／unsupported／failed／ready(query)）
  → ready：_AdminHome push 明細頁，StudentOverviewCubit 帶入 period／siteId／school／category
```

- 據點、學校、分類以 schema `enum` 限制 AI 只能選清單內的值；回來後再以本機清單對應成 ID，對不到就忽略。
- 期間：AI 回 `granularity` 與 `anchorDate`（YYYY-MM-DD，期間內任一天）；本機用 `OverviewPeriod` 算起訖，晚於今天的改成今天所在那期。
- 分類鍵值沿用 `OverviewReportKind.categories`（`student_overview_report_view.dart`）。

## Task list

依賴：`A1 → B1 → D1`

### A1 — 問句翻譯服務
- Status: ✅ 實作完成（待 PR 驗收）
- 要做什麼：`ReportQuery` 模型；`ReportQueryInterpreter` 介面；`GeminiReportQueryInterpreter`（REST、schema、姓名遮蔽、逾時、驗證對應）。
- 🧪 T1～T4、T6、T7（以假 HTTP client 驗證送出內容與解析）。

### B1 — 首頁問句列與明細頁帶入
- Status: ✅ 實作完成（待 PR 驗收）
- Depends on: A1
- 要做什麼：`ReportAskCubit`；正式元件 `OverviewAskBar`、`OverviewAiQueryBanner`（SystemTheme token）；首頁接線；`StudentOverviewCubit` 加 `initialSchool`；明細頁顯示橫幅；Widgetbook 案例與 `docs/design-system-components.json` 登錄。
- 🧪 T5、T8、T9、T10。

### A2 — 年級篩選接 FB-A8
- Status: ✅ 實作完成：`StudentsRepoProfileDirectory` 取 `currentGrade`，清單依小一～高三排序，示範資料加合成年級。

### A3 — 缺勤警報跨期間
- Status: ✅ 實作完成：`StudentOverviewService.fetchStart` 往前多讀 31 天，`longestAbsence(notBefore:)` 只列與本期重疊的連續缺勤。

### D1 — 真實呼叫與畫面驗證
- Status: ✅ 本機真實 Gemini 已驗；部署待使用者同意
- 要做什麼：以示範資料實際問 T1～T3；三尺寸明暗截圖；部署須使用者同意。

## 驗收情境（test case）

| # | 情境 | 預期 |
| --- | --- | --- |
| T1 | 「東區上個月請病假的學生」 | 出席報表・月・上個月・示範東區據點・病假 |
| T2 | 「今年誰最需要關注」 | 重點關注報表・年・今年 |
| T3 | 「這週有誰連續缺課」 | 缺勤警報報表・週・本週 |
| T4 | 問句含學生姓名 | 送出的文字已換成「某位學生」，送出內容不含任何學生名單或紀錄 |
| T5 | AI 判定做不到（例：「誰數學最好」） | 首頁顯示原因與範例，不換頁 |
| T6 | AI 回不存在的據點／學校／分類，或未來日期 | 忽略該條件／改成本期，不當機 |
| T7 | AI 未開通、網路錯誤、逾時、格式錯 | 首頁顯示「AI 暫時無法使用」，dashboard 照常 |
| T8 | 進入明細頁 | 顯示原問句與 AI 理解的條件，篩選可手動改 |
| T9 | 空白問句、處理中 | 送出鈕停用；處理中顯示進度且不能重送 |
| T10 | 1194×834、834×1194、507×768，Light／Dark | 問句列與橫幅不溢出、觸控目標 ≥ 44 |

## 實測證據（2026-12-01）

- 自動：根目錄 342 項、Widgetbook 111 項測試通過；`flutter analyze` 0 error（3 個既有 warning）。新測試 `test/report_query_test.dart`（15 項，含送出內容不含姓名、錯誤處理）、`student_overview_test.dart` 新增跨期間警報與 AI 截圖。
- 真實 Gemini（本機 Web、`?demo=1` 合成資料、`gemini-3.5-flash-lite`）：
  - 「東區上個月請病假的學生」→ 請假報表・2026 年 11 月・示範東區據點・病假（約 2 秒）。
  - 「這週有誰連續缺課」→ 缺勤警報報表・本週・持續中；修正後列出示範同學03（11/26–12/1，4 次）與示範同學27。
  - 「示範國小三年級這個月的出席狀況」→ 出席報表・12 月・示範國小・小三。
  - 「…誰數學最好」→ 留在首頁，顯示「本系統無法查詢學生成績或數學表現…」。
- 截圖：`build/overview-qa/ai-*`（改前／改後首頁、明細頁 AI 理解成，1194×834、834×1194、507×768 明暗；處理中、做不到、無法使用）。

## 變更紀錄

- 2026-12-01：建立 working doc；使用者看過 GenUI 評估後回覆「先做 demo」，採兩步走的第一步；D1～D8 採預設。
- 2026-12-01：使用者回覆：Console 由我開（已用 CLI 開通）、GenUI alpha 沒關係（排第二步）、問 Google 是否保護資料（已查條款說明）、年級這類技術問題應自行處理。範圍加入年級篩選與警報跨期間修正（D9～D11）。模型改 flash-lite。
- 2026-12-01：完成 A1、B1、A2、A3；本機真實 Gemini 驗證 T1～T3、T5 與學校＋年級問句。
- 2026-12-01：PR #62 合併；使用者回覆「要部署」，自 master `55b2df2` 部署 `yellow-ribbon-growing-admin`，線上 `?demo=1` 問「這週有誰連續缺課」列出示範同學03、27。
