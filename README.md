# README

Codex Desktop（Microsoft Store 版）離線安裝用。

## 用法

1. 下載最新版離線安裝檔  
   `Download-Latest-CodexOffline.bat`
2. 在新機安裝（系統管理員）  
   `Install-CodexOffline.bat`
3. 移除（系統管理員）  
   `Uninstall-CodexOffline.bat`

## 注意事項

- Microsoft Store 要求「下載套件資訊需要 Microsoft Entra 驗證」，**下載步驟必須在可連網、使用可登入的 Microsoft Entra登入、且帳號有 Store 套件下載權限**的電腦上執行。
- 下載機需要可用的 `winget`（通常來自 App Installer）；若 `winget` 不可用，先更新/安裝 App Installer。
- 安裝與移除都需要系統管理員權限（bat 會自動要求提權）。
- 離線安裝檔請用與目標機器相同架構（目前為 x64）版本。
- 建議先驗證檔案完整性（SHA256），再帶到新機安裝。
- 新機可離線安裝，但首次啟用/登入 Codex 帳號仍可能需要網路。

## 目前離線安裝包資訊（自動更新）

- 版本：`26.611.8273.0`
- 檔案：`downloads\OpenAI.Codex_26.611.8273.0_Desktop_X64.msix`
