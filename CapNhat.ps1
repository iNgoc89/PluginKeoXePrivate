# Tool cập nhật plugin Kéo xe (KTKeoXe) cho Kiếm Thế Offline.
# Tải bản mới nhất từ GitHub và chép vào client. Cách dùng: bấm đúp CapNhat.bat
#   CapNhat.bat                 -> kiểm tra, có bản mới thì cập nhật
#   CapNhat.bat -Client "D:\KiemThe_Offline\client"   -> chỉ định thư mục client
#   CapNhat.bat -Force          -> cài lại dù đang là bản mới nhất
param([string]$Client = '', [switch]$Force)

$ErrorActionPreference = 'Stop'
$Repo   = 'iNgoc89/PluginKeoXePrivate'          # chủ/tên repo trên GitHub
$Branch = 'main'
$Plugin = 'interface\KTKeoXe'
$UserDir = 'user\KTKeoXe'
$CfgFile = Join-Path $PSScriptRoot 'CapNhat.cfg'

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$Headers = @{ 'User-Agent' = 'KTKeoXe-CapNhat'; 'Cache-Control' = 'no-cache' }

function Write-Loi($s) { Write-Host $s -ForegroundColor Red }

function Get-Client {
    param([string]$Goi)
    if ($Goi) { return $Goi.Trim('"').TrimEnd('\') }
    if (Test-Path $CfgFile) {
        $luu = (Get-Content $CfgFile -Encoding UTF8 -TotalCount 1).Trim()
        if ($luu -and (Test-Path (Join-Path $luu 'Game.exe'))) { return $luu }
    }
    $doan = ''
    foreach ($o in 'C', 'D', 'E', 'F', 'G') {
        $thu = "${o}:\KiemThe_Offline\client"
        if (Test-Path (Join-Path $thu 'Game.exe')) { $doan = $thu; break }
    }
    $nhap = Read-Host "Thư mục client của game (chứa Game.exe) [$doan]"
    if ($nhap) { return $nhap.Trim().Trim('"').TrimEnd('\') }
    return $doan
}

# Phiên bản dạng 2026.12.13.1 -> so sánh từng phần
function ConvertTo-Ver([string]$s) {
    $s = ($s + '').Trim()
    if ($s -match '^\d+(\.\d+){0,3}$') { return [version]($s + ('.0' * (3 - ($s.Split('.').Count - 1)))) }
    return [version]'0.0.0.0'
}

try {
    Write-Host '=== Cập nhật plugin Kéo xe ===' -ForegroundColor Cyan
    $Client = Get-Client $Client
    if (-not $Client -or -not (Test-Path (Join-Path $Client 'Game.exe'))) {
        Write-Loi "Không thấy Game.exe trong '$Client'. Chạy lại và nhập đúng thư mục client."
        exit 1
    }
    Set-Content -Path $CfgFile -Value $Client -Encoding UTF8

    $verFile = Join-Path $Client "$Plugin\version.txt"
    $verLocal = if (Test-Path $verFile) { (Get-Content $verFile -TotalCount 1).Trim() } else { '' }

    Write-Host 'Đang kiểm tra bản mới trên GitHub...'
    $api = "https://api.github.com/repos/$Repo/contents/client/interface/KTKeoXe/version.txt?ref=$Branch"
    $verRemote = (Invoke-RestMethod -Uri $api -Headers ($Headers + @{ Accept = 'application/vnd.github.raw' })).ToString().Trim()
    Write-Host ("Bản đang dùng : " + $(if ($verLocal) { $verLocal } else { '(chưa rõ)' }))
    Write-Host "Bản trên GitHub: $verRemote"

    if (-not $Force -and $verLocal -and (ConvertTo-Ver $verLocal) -ge (ConvertTo-Ver $verRemote)) {
        Write-Host 'Đang là bản mới nhất, không cần cập nhật.' -ForegroundColor Green
        exit 0
    }

    # Tải toàn bộ repo (zip) và giải nén vào thư mục tạm
    $tmp = Join-Path $env:TEMP ("KTKeoXe_capnhat_" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force $tmp | Out-Null
    $zip = Join-Path $tmp 'repo.zip'
    Write-Host 'Đang tải bản mới...'
    Invoke-WebRequest -Uri "https://codeload.github.com/$Repo/zip/refs/heads/$Branch" -Headers $Headers -OutFile $zip -UseBasicParsing
    Expand-Archive -Path $zip -DestinationPath $tmp -Force
    $goc = Get-ChildItem $tmp -Directory | Select-Object -First 1
    $nguon = Join-Path $goc.FullName 'client'
    if (-not (Test-Path (Join-Path $nguon "$Plugin\KTKeoXe.lua"))) { throw 'File tải về không đúng cấu trúc (thiếu KTKeoXe.lua).' }

    # Sao lưu bản cũ (giữ 3 bản gần nhất) để quay lại khi cần
    $dichPlugin = Join-Path $Client $Plugin
    if (Test-Path $dichPlugin) {
        $saoLuu = Join-Path $PSScriptRoot 'sao_luu'
        $ten = (Get-Date -Format 'yyyyMMdd_HHmmss') + '_' + $(if ($verLocal) { $verLocal } else { 'cu' })
        New-Item -ItemType Directory -Force (Join-Path $saoLuu $ten) | Out-Null
        Copy-Item (Join-Path $dichPlugin '*') (Join-Path $saoLuu $ten) -Recurse -Force
        Get-ChildItem $saoLuu -Directory | Sort-Object Name -Descending | Select-Object -Skip 3 |
            Remove-Item -Recurse -Force
        Write-Host "Đã sao lưu bản cũ vào sao_luu\$ten"
    }

    # 1) Plugin: chép đè
    robocopy (Join-Path $nguon $Plugin) $dichPlugin /E /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Lỗi khi chép $Plugin" }
    Write-Host "Đã cập nhật $Plugin"

    # 2) Dữ liệu người dùng (quai_phan_don.txt, cài đặt nhân vật): chỉ chép file chưa có
    if (Test-Path (Join-Path $nguon $UserDir)) {
        robocopy (Join-Path $nguon $UserDir) (Join-Path $Client $UserDir) /E /XC /XN /XO /NFL /NDL /NJH /NJS /NP | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "Lỗi khi chép $UserDir" }
        Write-Host "Đã kiểm tra $UserDir (giữ nguyên file đã có)"
    }

    # 3) Tự cập nhật chính tool này (có hiệu lực từ lần chạy sau). Không ghi đè CapNhat.bat vì cmd
    #    đang đọc dở file đó.
    $moi = Join-Path $goc.FullName 'CapNhat.ps1'
    if (Test-Path $moi) { Copy-Item $moi (Join-Path $PSScriptRoot 'CapNhat.ps1') -Force }

    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "Hoàn tất: đã lên bản $verRemote." -ForegroundColor Green
    if (Get-Process Game -ErrorAction SilentlyContinue) {
        Write-Host 'Game đang mở: thoát hẳn game rồi vào lại để nạp bản mới.' -ForegroundColor Yellow
    } else {
        Write-Host 'Mở game như bình thường để dùng bản mới.'
    }
    exit 0
}
catch {
    Write-Loi ("Cập nhật thất bại: " + $_.Exception.Message)
    Write-Loi 'Kiểm tra kết nối mạng rồi chạy lại. Plugin đang dùng không bị thay đổi nếu lỗi xảy ra trước bước chép.'
    exit 1
}
