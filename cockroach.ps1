
$ErrorActionPreference = "Stop"

$basePath = $PSScriptRoot
$configPath = Join-Path $basePath "path.txt"
$logPath = Join-Path $basePath "cockroach.log"

Clear-Host

# ==========================================
# STEP 1. 讀取設定檔並隨機選出20個子目錄
# ==========================================

if (-not (Test-Path -LiteralPath $configPath -PathType Leaf)) {
    Write-Host "找不到 path.txt" -ForegroundColor Red
    pause
    exit
}

$rootPaths = Get-Content -LiteralPath $configPath -Encoding UTF8
$allDirs = @()

foreach ($root in $rootPaths) {

    $root = $root.Trim()

    if ([string]::IsNullOrWhiteSpace($root)) {
        continue
    }

    if (Test-Path -LiteralPath $root -PathType Container) {

        Write-Host "正在掃描：$root"

        $allDirs += @(
            Get-ChildItem -LiteralPath $root `
                -Directory `
                -Recurse `
                -ErrorAction SilentlyContinue |
            Select-Object -ExpandProperty FullName
        )
    }
    else {
        Write-Host "目錄不存在：$root" -ForegroundColor Yellow
    }
}

# 排除重複目錄
$allDirs = @($allDirs | Sort-Object -Unique)

if ($allDirs.Count -eq 0) {
    Write-Host "沒有可供蟑螂移動的子目錄" -ForegroundColor Red
    pause
    exit
}

# 隨機選出最多20個目錄
$count = [Math]::Min(20, $allDirs.Count)

$selectedDirs = @(
    $allDirs | Get-Random -Count $count
)

# 將選定的目錄寫入LOG
$selectedDirs | Set-Content -LiteralPath $logPath -Encoding UTF8

Write-Host ""
Write-Host "已選出 $count 個蟑螂藏身目錄" -ForegroundColor Green
Write-Host "LOG：$logPath"
Write-Host ""

# ==========================================
# STEP 2. 輸入蟑螂起始路徑及停留秒數
# ==========================================

do {
    $currentPath = (Read-Host "請輸入蟑螂起始路徑").Trim().Trim('"')

    if (-not (Test-Path -LiteralPath $currentPath -PathType Leaf)) {
        Write-Host "蟑螂檔案不存在，請重新輸入" -ForegroundColor Red
    }

} until (Test-Path -LiteralPath $currentPath -PathType Leaf)

$currentPath = (Get-Item -LiteralPath $currentPath).FullName

do {
    $inputN = Read-Host "請輸入蟑螂停留秒數 N"
    $N = 0

    $valid = [int]::TryParse($inputN, [ref]$N) -and ($N -gt 0)

    if (-not $valid) {
        Write-Host "請輸入大於0的整數" -ForegroundColor Red
    }

} until ($valid)

$fileName = [System.IO.Path]::GetFileName($currentPath)

# ==========================================
# 動畫參數
# ==========================================

$dead = $false

# 蟑螂移動範圍
$width = 40

# 動畫更新間隔（毫秒）
$animationInterval = 100

# 蟑螂每次移動的字元數
$moveSpeed = 1

# ==========================================
# STEP 3 ~ STEP 5. 蟑螂不斷移動
# ==========================================

while (-not $dead) {

    # 確認蟑螂仍然存在
    if (-not (Test-Path -LiteralPath $currentPath -PathType Leaf)) {
        $dead = $true
        break
    }

    $currentDir = Split-Path -Parent $currentPath

    # 排除目前所在目錄、不存在的目錄、
    # 以及已經存在同名檔案的目錄
    $availableDirs = @(
        $selectedDirs | Where-Object {
            ($_ -ne $currentDir) -and
            (Test-Path -LiteralPath $_ -PathType Container) -and
            (-not (Test-Path -LiteralPath (Join-Path $_ $fileName)))
        }
    )

    # 如果沒有其他目錄，但目前目錄仍在清單內，
    # 則允許蟑螂繼續停留在原地
    if ($availableDirs.Count -eq 0) {

        if ($selectedDirs -contains $currentDir) {
            $targetDir = $currentDir
        }
        else {
            Write-Host ""
            Write-Host "沒有可移動的目錄" -ForegroundColor Yellow
            break
        }
    }
    else {
        # STEP 3. 隨機選出下一個目錄
        $targetDir = $availableDirs | Get-Random
    }

    $newPath = Join-Path $targetDir $fileName

    # 如果目的地與目前位置不同，才移動檔案
    if ($newPath -ne $currentPath) {

        try {
            Move-Item -LiteralPath $currentPath `
                -Destination $newPath `
                -ErrorAction Stop
        }
        catch {
            if (-not (Test-Path -LiteralPath $currentPath -PathType Leaf)) {
                $dead = $true
            }
            else {
                Write-Host ""
                Write-Host "蟑螂移動失敗：$_" -ForegroundColor Red
            }

            break
        }
    }

    $currentPath = $newPath

    # ======================================
    # STEP 4. 顯示新路徑、動畫及倒數計時
    # ======================================

    Clear-Host

    # 第一行：蟑螂目前所在路徑
    Write-Host $currentPath -ForegroundColor Cyan

    # 記錄動畫起始行
    # 避免路徑過長而換行時覆蓋路徑文字
    $animationTop = [Console]::CursorTop

    $timer = [System.Diagnostics.Stopwatch]::StartNew()

    $position = 0
    $direction = 1
    $frame = 0

    # 隱藏游標
    [Console]::CursorVisible = $false

    try {

        while ($true) {

            # 偵測蟑螂檔案是否存在
            if (-not (Test-Path -LiteralPath $currentPath -PathType Leaf)) {
                $dead = $true
                break
            }

            # 計算剩餘秒數
            $remaining = [Math]::Max(
                0,
                [Math]::Ceiling($N - $timer.Elapsed.TotalSeconds)
            )

            # ==================================
            # 六隻腳交替擺動
            # ==================================

            $frame = ($frame + 1) % 2

            if ($frame -eq 0) {
                $legsTop    = ' \ | / '
                $legsBottom = ' / | \ '
            }
            else {
                $legsTop    = ' / | \ '
                $legsBottom = ' \ | / '
            }

            # ==================================
            # 根據移動方向改變蟑螂頭部
            # ==================================

            if ($direction -eq 1) {
                $body = '<====o>'
            }
            else {
                $body = '<o====>'
            }

            # ==================================
            # 計算動畫可用寬度
            # ==================================

            $lineWidth = [Math]::Max(
                1,
                [Console]::WindowWidth - 1
            )

            $maxPosition = [Math]::Max(
                0,
                [Math]::Min($width, $lineWidth - $body.Length)
            )

            $position = [Math]::Min($position, $maxPosition)

            $space = " " * $position

            # 組合蟑螂的三行圖案
            $line1 = "$space$legsTop"
            $line2 = "$space$body"
            $line3 = "$space$legsBottom"
            $line4 = "Remaining: $remaining sec"

            # ==================================
            # 將游標移回動畫起始位置
            # ==================================

            [Console]::SetCursorPosition(0, $animationTop)

            # 繪製蟑螂上方三隻腳
            Write-Host ($line1.PadRight($lineWidth)) `
                -ForegroundColor Green

            # 繪製蟑螂身體
            Write-Host ($line2.PadRight($lineWidth)) `
                -ForegroundColor Green

            # 繪製蟑螂下方三隻腳
            Write-Host ($line3.PadRight($lineWidth)) `
                -ForegroundColor Green

            # 顯示倒數秒數
            Write-Host ($line4.PadRight($lineWidth)) `
                -ForegroundColor Yellow

            # 倒數結束
            if ($remaining -le 0) {
                break
            }

            # ==================================
            # 計算蟑螂下一個位置
            # ==================================

            $position += ($direction * $moveSpeed)

            # 抵達右側邊界，轉向左方
            if ($position -ge $maxPosition) {
                $position = $maxPosition
                $direction = -1
            }

            # 抵達左側邊界，轉向右方
            elseif ($position -le 0) {
                $position = 0
                $direction = 1
            }

            # 等待下一個動畫影格
            Start-Sleep -Milliseconds $animationInterval
        }
    }
    finally {

        # 恢復游標顯示
        [Console]::CursorVisible = $true

        $timer.Stop()
    }

    # ======================================
    # STEP 5.
    # 倒數結束後，以目前路徑作為起始路徑
    # 回到STEP 3
    # ======================================
}

# ==========================================
# STEP 6. 蟑螂死亡
# ==========================================

[Console]::CursorVisible = $true

Write-Host ""
Write-Host ""

if ($dead) {

    Write-Host "cockRoach died" -ForegroundColor Red
}
else {

    Write-Host "cockRoach stopped" -ForegroundColor Yellow
}

pause
