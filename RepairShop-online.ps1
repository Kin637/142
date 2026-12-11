# บันทึกไฟล์นี้เป็น UTF-8 with BOM เพื่อรองรับตัวอักษรภาษาไทยใน Windows PowerShell
Add-Type -AssemblyName System.Windows.Forms, System.Drawing, Microsoft.VisualBasic
[Windows.Forms.Application]::EnableVisualStyles()

$ShopPassword = "s"   # เปลี่ยนรหัสตรงนี้
$QrPath = "https://raw.githubusercontent.com/USERNAME/REPO/main/qr.png"   # แก้เป็นลิงก์รูป QR ของร้าน หรือพาธไฟล์ในเครื่อง เช่น C:\Shop\qr.png

function Ask($text) {
    return ([Windows.Forms.MessageBox]::Show($text, "ร้านซ่อมคอม", "YesNo", "Question") -eq "Yes")
}

function Say($text) {
    [void][Windows.Forms.MessageBox]::Show($text, "ร้านซ่อมคอม")
}

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($id)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-IsAdmin)) {
    Say "ยังไม่ได้เปิดด้วยสิทธิ์ Administrator`nกรุณาคลิกขวาที่ PowerShell แล้วเลือก Run as administrator"
    return
}

$p = [Microsoft.VisualBasic.Interaction]::InputBox("ใส่รหัสร้าน (คำนึงถึงตัวพิมพ์ใหญ่-เล็ก)", "เข้าสู่ระบบ")
if ([string]::IsNullOrEmpty($p) -or ($p -cne $ShopPassword)) {
    Say "รหัสไม่ถูกต้อง หรือยกเลิกการเข้าสู่ระบบ"
    return
}

$form = New-Object Windows.Forms.Form -Property @{
    Text          = "ร้านซ่อมคอม"
    Width         = 640
    Height        = 570
    StartPosition = "CenterScreen"
    FormBorderStyle = "FixedDialog"
    MaximizeBox   = $false
}

$log = New-Object Windows.Forms.TextBox -Property @{
    Multiline  = $true
    ReadOnly   = $true
    ScrollBars = "Vertical"
    Left       = 10
    Top        = 180
    Width      = 605
    Height     = 285
}
$form.Controls.Add($log)

function Write-Log($t) {
    $stamp = (Get-Date).ToString("HH:mm:ss")
    $log.AppendText("[$stamp] $t`r`n")
    $log.SelectionStart = $log.Text.Length
    $log.ScrollToCaret()
    [Windows.Forms.Application]::DoEvents()
}

function Add-Button($text, $left, $top, $width, $height, $action) {
    $b = New-Object Windows.Forms.Button -Property @{
        Text   = $text
        Left   = $left
        Top    = $top
        Width  = $width
        Height = $height
    }
    $b.Add_Click($action)
    $form.Controls.Add($b)
    return $b
}

$null = Add-Button "1. เช็กเครื่อง" 10 10 195 40 {
    Write-Log "เริ่มเช็กข้อมูลเครื่อง..."
    try {
        $os = Get-CimInstance Win32_OperatingSystem
        Write-Log "Windows: $($os.Caption)"
        Write-Log ("แรม: {0:N1} GB (ว่าง {1:N1} GB)" -f ($os.TotalVisibleMemorySize / 1MB), ($os.FreePhysicalMemory / 1MB))

        $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
        Write-Log ("พื้นที่ว่าง ($env:SystemDrive): {0:N1} / {1:N1} GB" -f ($d.FreeSpace / 1GB), ($d.Size / 1GB))

        Get-PhysicalDisk -EA SilentlyContinue | ForEach-Object {
            Write-Log "ดิสก์: $($_.FriendlyName) - $($_.HealthStatus)"
        }
        Get-CimInstance Win32_StartupCommand -EA SilentlyContinue | ForEach-Object {
            Write-Log "เปิดพร้อมเครื่อง: $($_.Name)"
        }
    }
    catch {
        Write-Log "เกิดข้อผิดพลาดระหว่างเช็กเครื่อง: $_"
    }
}

$null = Add-Button "2. จ่ายเงิน (QR)" 212 10 195 40 {
    $rawPrice = [Microsoft.VisualBasic.Interaction]::InputBox("ราคา (บาท)", "คิดราคา")
    if ([string]::IsNullOrWhiteSpace($rawPrice)) { return }

    $parsedPrice = 0.0
    if (-not [double]::TryParse($rawPrice, [ref]$parsedPrice) -or $parsedPrice -le 0) {
        Say "กรุณากรอกตัวเลขราคาที่มากกว่า 0"
        return
    }

    $q = New-Object Windows.Forms.Form -Property @{
        Text          = "ยอดชำระ $parsedPrice บาท (ได้รับเงินแล้วร้านจะปิดหน้านี้)"
        Width         = 460
        Height        = 500
        StartPosition = "CenterScreen"
    }
    $img = New-Object Windows.Forms.PictureBox -Property @{
        Dock     = "Fill"
        SizeMode = "Zoom"
    }

    try {
        if ($QrPath -match "^https?://") {
            $wc = New-Object System.Net.WebClient
            $bytes = $wc.DownloadData($QrPath)
            $ms = New-Object System.IO.MemoryStream(,$bytes)
            $img.Image = [System.Drawing.Image]::FromStream($ms)
        }
        elseif (Test-Path -LiteralPath $QrPath) {
            $img.Image = [System.Drawing.Image]::FromFile((Resolve-Path -LiteralPath $QrPath).Path)
        }
        else {
            throw "ไม่พบไฟล์หรือลิงก์ QR: $QrPath"
        }
    }
    catch {
        Say "โหลดรูป QR ไม่สำเร็จ: $_"
        return
    }

    $q.Controls.Add($img)
    [void]$q.ShowDialog()
    if ($img.Image) { $img.Image.Dispose() }
    Write-Log "ปิดหน้า QR แล้ว ยอด $parsedPrice บาท"
}

$list = New-Object Windows.Forms.CheckedListBox -Property @{
    Left         = 10
    Top          = 60
    Width        = 605
    Height       = 110
    CheckOnClick = $true
}
$form.Controls.Add($list)

$fix = [ordered]@{
    "พื้นที่ดิสก์เหลือน้อย" = {
        Get-ChildItem $env:TEMP -File -Recurse -EA SilentlyContinue |
            Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-7) } |
            Remove-Item -Force -EA SilentlyContinue
    }
    "ไฟล์ระบบ Windows" = {
        DISM /Online /Cleanup-Image /RestoreHealth | Out-Null
        Write-Log "DISM ExitCode: $LASTEXITCODE"
        sfc /scannow | Out-Null
        Write-Log "SFC ExitCode: $LASTEXITCODE"
    }
    "อินเทอร์เน็ต/DNS" = {
        ipconfig /flushdns | Out-Null
        Write-Log "Flush DNS ExitCode: $LASTEXITCODE"
    }
    "เครื่องพิมพ์ค้าง" = {
        Restart-Service Spooler -Force
    }
    "สแกนไวรัสด้วย Windows Defender" = {
        Start-MpScan -ScanType QuickScan
    }
}

$null = Add-Button "3. ซ่อมหมวดที่เลือก" 414 10 201 40 {
    $picked = @($list.CheckedItems)
    if ($picked.Count -eq 0) {
        Say "กด 'ตรวจหาอาการ' หรือติ๊กเลือกหมวดที่ต้องการซ่อมก่อน"
        return
    }

    $confirmMsg = "ลูกค้ายินยอม สำรองข้อมูลแล้ว และร้านได้รับเงินแล้วใช่ไหม`n`n" + ($picked -join "`n")
    if (-not (Ask $confirmMsg)) { return }

    foreach ($c in $picked) {
        Write-Log "กำลังทำ: $c (ห้ามปิดหน้าต่าง)"
        try {
            & $fix[$c]
            Write-Log "ทำเสร็จ: $c"
        }
        catch {
            Write-Log "ไม่สำเร็จ: $c - $_"
        }
    }

    if (Ask "ต้องการรีสตาร์ตเครื่องไหม") {
        Restart-Computer -Force
    }
}

$null = Add-Button "ตรวจหาอาการ" 10 475 605 40 {
    Write-Log "กำลังตรวจหาอาการเบื้องต้น..."
    $list.Items.Clear()

    $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
    $h = ""
    try {
        $h = DISM /Online /Cleanup-Image /CheckHealth 2>&1 | Out-String
    }
    catch {
        $h = "$_"
    }

    $hasPrintJob = $false
    try {
        $printers = Get-Printer -EA Stop
        foreach ($pr in $printers) {
            $jobs = Get-PrintJob -PrinterName $pr.Name -EA SilentlyContinue
            if ($jobs) { $hasPrintJob = $true; break }
        }
    }
    catch {
        $hasPrintJob = $false
    }

    $dnsOk = $false
    try {
        $null = Resolve-DnsName microsoft.com -EA Stop
        $dnsOk = $true
    }
    catch {
        $dnsOk = $false
    }

    $found = @{
        "พื้นที่ดิสก์เหลือน้อย"            = ($d.Size -gt 0) -and (($d.FreeSpace / $d.Size) -lt 0.15)
        "ไฟล์ระบบ Windows"               = ($h -match "repairable")
        "อินเทอร์เน็ต/DNS"               = (-not $dnsOk)
        "เครื่องพิมพ์ค้าง"               = $hasPrintJob
        "สแกนไวรัสด้วย Windows Defender" = $false
    }

    foreach ($k in $fix.Keys) {
        $checked = [bool]$found[$k]
        [void]$list.Items.Add($k, $checked)
        if ($checked) {
            Write-Log "พบอาการ: $k"
        }
    }
    Write-Log "ตรวจเสร็จ เลือกหมวดเพิ่มเองได้"
}

[void]$form.ShowDialog()
