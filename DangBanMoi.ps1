# CHỈ DÀNH CHO NGƯỜI GIỮ REPO: đưa bản plugin Kéo xe đang dùng lên GitHub để mọi người cập nhật.
# Cách dùng: bấm đúp DangBanMoi.bat (cần đã đăng nhập: gh auth login)
#   DangBanMoi.bat -GhiChu "Thêm tab Đối thủ"
#   DangBanMoi.bat -Client "D:\KiemThe_Offline\client"
param([string]$Client = 'C:\KiemThe_Offline\client', [string]$GhiChu = '')

$ErrorActionPreference = 'Stop'
# git / gh có thể chưa nằm trong PATH của Windows: thêm các chỗ cài mặc định
foreach ($d in "$env:ProgramFiles\Git\cmd", "${env:ProgramFiles(x86)}\Git\cmd", "$env:LOCALAPPDATA\Programs\Git\cmd",
               "$env:ProgramFiles\GitHub CLI") {
    if ($d -and (Test-Path $d) -and ($env:Path -notlike "*$d*")) { $env:Path = "$d;$env:Path" }
}
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Host 'Không tìm thấy git. Cài Git for Windows rồi chạy lại.' -ForegroundColor Red
    exit 1
}
$repo = $PSScriptRoot
Set-Location $repo

# Chỉ các file này được đưa lên (không đưa cài đặt nhân vật, nhật ký, mục tiêu...)
$files = @(
    'interface\KTKeoXe\KTKeoXe.lua',
    'interface\KTKeoXe\KTKeoXe.ini',
    'interface\KTKeoXe\plugincfg.ini',
    'user\KTKeoXe\quai_phan_don.txt'
)

try {
    if (-not (Test-Path (Join-Path $Client 'interface\KTKeoXe\KTKeoXe.lua'))) { throw "Không thấy plugin trong $Client" }
    foreach ($f in $files) {
        $src = Join-Path $Client $f
        if (-not (Test-Path $src)) { continue }
        $dst = Join-Path $repo "client\$f"
        New-Item -ItemType Directory -Force (Split-Path $dst) | Out-Null
        Copy-Item $src $dst -Force
    }

    git add -A
    git diff --cached --quiet
    if ($LASTEXITCODE -eq 0) {
        Write-Host 'Không có thay đổi nào so với bản trên GitHub, không cần đăng.' -ForegroundColor Yellow
        exit 0
    }

    # Số phiên bản: năm.tháng.ngày.số_lần_trong_ngày
    $verFile = Join-Path $repo 'client\interface\KTKeoXe\version.txt'
    $homNay = Get-Date -Format 'yyyy.M.d'
    $cu = if (Test-Path $verFile) { (Get-Content $verFile -TotalCount 1).Trim() } else { '' }
    $n = 1
    if ($cu -like "$homNay.*") { $n = [int]($cu.Split('.')[3]) + 1 }
    $ver = "$homNay.$n"
    [IO.File]::WriteAllText($verFile, "$ver`n")
    # bản trong client của mình cũng ghi số phiên bản, để tool cập nhật biết đang là bản mới nhất
    Copy-Item $verFile (Join-Path $Client 'interface\KTKeoXe\version.txt') -Force

    if (-not $GhiChu) { $GhiChu = Read-Host 'Ghi chú cho bản này (Enter để bỏ qua)' }
    $msg = "Bản $ver"
    if ($GhiChu) { $msg = "$msg`: $GhiChu" }
    git add -A
    git commit -q -m $msg
    if ($LASTEXITCODE -ne 0) { throw 'git commit lỗi' }
    git push -q origin main
    if ($LASTEXITCODE -ne 0) { throw 'git push lỗi (đã đăng nhập gh auth login chưa?)' }
    Write-Host "Đã đăng $msg. Mọi người chạy CapNhat.bat để cập nhật." -ForegroundColor Green
}
catch {
    Write-Host ("Lỗi: " + $_.Exception.Message) -ForegroundColor Red
    exit 1
}
