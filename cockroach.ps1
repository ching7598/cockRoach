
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

$dead = $false
$width = 30
$position = 0
$direction = 1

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

    if ($availableDirs.Count -eq 0) {
        Write-Host ""
        Write-Host "沒有其他可移動的目錄" -ForegroundColor Yellow
        break
    }

    # STEP 3. 隨機選出下一個目錄
    $targetDir = $availableDirs | Get-Random
    $newPath = Join-Path $targetDir $fileName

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

    $currentPath = $newPath

    # ======================================
    # STEP 4. 顯示新路徑、動畫及倒數計時
    # ======================================

    Clear-Host

    Write-Host $currentPath -ForegroundColor Cyan

    $timer = [System.Diagnostics.Stopwatch]::StartNew()

    $position = 0
    $direction = 1

    while ($true) {

        # 每次更新動畫時檢查蟑螂是否存在
        if (-not (Test-Path -LiteralPath $currentPath -PathType Leaf)) {
            $dead = $true
            break
        }

        $remaining = [Math]::Max(
            0,
            [Math]::Ceiling($N - $timer.Elapsed.TotalSeconds)
        )

        if ($direction -eq 1) {
            $roach = 'o==>'
        }
        else {
            $roach = '<==o'
        }

        $leftSpace = " " * $position
        $rightSpace = " " * ($width - $position)

        $animation = "[$leftSpace$roach$rightSpace] $remaining sec"

        # 在同一行更新動畫
        Write-Host "`r$($animation.PadRight(60))" `
            -NoNewline `
            -ForegroundColor Green

        if ($remaining -le 0) {
            break
        }

        # 計算蟑螂下一個位置
        $position += $direction

        if ($position -ge $width) {
            $position = $width
            $direction = -1
        }
        elseif ($position -le 0) {
            $position = 0
            $direction = 1
        }

        Start-Sleep -Milliseconds 100
    }

    $timer.Stop()

    # STEP 5.
    # 倒數結束後，以目前路徑作為起始路徑
    # 回到STEP 3
}

# ==========================================
# STEP 6. 蟑螂死亡
# ==========================================

Write-Host ""
Write-Host ""

if ($dead) {
    Write-Host "cockRoach died" -ForegroundColor Red
}
else {
    Write-Host "cockRoach stopped" -ForegroundColor Yellow
}

pause
