<!--
一個 PR 對應一個 issue。下方「完工證明」是 review 的依據，請逐段填寫，不適用的段落寫「不適用」並說明原因。
本 repo 是公開的：截圖只能用測試資料（Widgetbook 假資料或本機模擬資料庫），不得出現真實學生、家長或老師的資料。
-->

## 對應 issue

Closes #

## 改了什麼

寫行為的改變，不貼 diff。根因修正那一列加粗。

| 檔案 | 行為改變 |
| --- | --- |
|  |  |

沒改、但 reviewer 可能以為會改的：

## 完工證明

### 驗收條件（逐條對照 issue）

- [ ] 條件：證據（測試名稱、截圖或紀錄）

### 截圖（改前 → 改後）

| 尺寸 | 改前 | 改後 |
| --- | --- | --- |
| iPad 橫向 1194×834 |  |  |
| iPad 直向 834×1194 |  |  |
| 分割視窗 507×768 |  |  |

- 存放位置：`evidence` 分支的 `<issue 編號>/` 資料夾
- 拍攝環境：Widgetbook／Web 預覽／iOS 模擬器（擇一寫明）
- 使用資料：測試資料（說明來源）

### 自動檢查

| 檢查 | 結果 |
| --- | --- |
| `flutter analyze` | error／warning／info 數，info 是否為既有 |
| `flutter test` | 通過數／總數 |
| Design System 檢查 `tool/check_design_system.ps1` |  |
| Firestore rules 測試（有改 rules 時） |  |

## 尚未驗證

沒驗到的項目寫在這裡，不寫成通過。

- [ ] iPad 實機
- [ ] 兩台 iPad 即時同步

## 上線注意事項

- 要先部署 Firestore rules：是／否
- 所有 iPad 都要更新到新版：是／否
- 其他：
