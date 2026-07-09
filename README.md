# Codex Desktop 離線安裝

## 安裝

在離線包資料夾內執行：

```bat
install-codex-desktop.bat
```

若已經在舊機下載好安裝包，且新機只要安裝、不重新下載、不製作 ZIP，請把整個資料夾複製到新機，至少要包含：

```text
install-codex-desktop.bat
uninstall-codex-desktop.bat
readme.md
packages\
  OpenAI.Codex_*.msix
  hashes.sha256.txt
```

到新機後直接執行：

```bat
install-codex-desktop.bat
```

不要在新機執行 `repack-codex-desktop-offline.bat`。

## 移除

在要移除 Codex Desktop 的使用者帳號中執行：

```bat
uninstall-codex-desktop.bat
```

看到移除確認提示時，輸入：

```text
YES
```

## 重建離線包

在可連網、具備 Microsoft Store 下載權限的電腦上執行：

```bat
repack-codex-desktop-offline.bat
```

若要把離線包整理成可搬到新機器的 ZIP，下載完成後執行：

```bat
make-codex-desktop-offline-zip.bat
```

輸出檔案：

```text
dist\CodexDesktopOffline.zip
```

## 注意事項

- Microsoft Store 要求「下載套件資訊需要 Microsoft Entra 驗證」，**下載步驟必須在可連網、使用可登入的 Microsoft Entra 登入、且帳號有 Store 套件下載權限**的電腦上執行。
- 下載機需要可用的 `winget`，通常來自 App Installer；若 `winget` 不可用，先更新或安裝 App Installer。
- 如果看到 `0x8a15005e` 或 `Failed when opening source`，代表 `winget` 還沒成功開啟 Microsoft Store source；依腳本提示輸入 `YES`，暫時啟用 `BypassCertificatePinningForMicrosoftStore` 後，會重試 `--skip-license` 下載。腳本會在結束時自動關回此設定。
- 如果腳本啟動時發現 `BypassCertificatePinningForMicrosoftStore` 已經是 Enabled，會詢問是否讓本次腳本結束時一起關回。
- 若腳本詢問 `Open Microsoft sign-in and try full offline-license download?`，輸入 `YES` 才會嘗試跳出 Microsoft 登入視窗。
- `--skip-license` 下載最多等待 1800 秒。若畫面已出現 `Downloading main packages` 或 `storeapps.f.tlu...`，代表已開始下載，請等待，不要改跑完整授權登入。
- 只要 `packages\` 已有 `.msixbundle`、`.appxbundle`、`.msix` 或 `.appx`，重跑 `repack-codex-desktop-offline.bat` 會直接寫入 hash 並結束，不會再次下載。
- 互動登入下載最多等待 900 秒；若登入視窗反覆出現，通常代表帳號沒有 Microsoft Entra Store 授權下載所需角色。
- `repack-codex-desktop-offline.bat` 會呼叫 `repack-codex-desktop-offline.ps1`，複製到新機或打包時兩個檔案都要保留。
- `make-codex-desktop-offline-zip.bat` 會呼叫 `make-codex-desktop-offline-zip.ps1`，並在安裝包存在時把版本寫入本檔。
- 安裝腳本會從目前資料夾與 `packages\` 尋找 `.msixbundle`、`.appxbundle`、`.msix`、`.appx`。
- 離線安裝只代表安裝過程不需要連到 Microsoft Store，不代表 Codex Desktop 功能可以完全離線使用。
