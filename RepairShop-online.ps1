# บันทึกไฟล์นี้เป็น UTF-8 with BOM เพื่อรองรับตัวอักษรภาษาไทยใน Windows PowerShell
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

# ================= ตั้งค่าร้าน =================
$ShopName     = "ระบบจัดการและตรวจซ่อมคอมพิวเตอร์"
$ShopPassword = "s"   # เปลี่ยนรหัสร้านตรงนี้
$QrPath       = "https://raw.githubusercontent.com/USERNAME/REPO/main/qr.png" # ลิงก์รูป QR หรือพาธไฟล์ในเครื่อง เช่น C:\Shop\qr.png
# ==============================================

# โทนสี UI (Modern Dark Slate)
$C_Bg        = [Drawing.Color]::FromArgb(24, 26, 32)
$C_Panel     = [Drawing.Color]::FromArgb(34, 38, 47)
$C_Header    = [Drawing.Color]::FromArgb(18, 20, 25)
$C_Accent    = [Drawing.Color]::FromArgb(59, 130, 246)   # น้ำเงิน
$C_Success   = [Drawing.Color]::FromArgb(16, 185, 129)   # เขียว
$C_Warning   = [Drawing.Color]::FromArgb(245, 158, 11)   # ส้ม
$C_Secondary = [Drawing.Color]::FromArgb(55, 65, 81)     # เทาเข้ม
$C_Text      = [Drawing.Color]::FromArgb(243, 244, 246)
$C_SubText   = [Drawing.Color]::FromArgb(156, 163, 175)
$C_Console   = [Drawing.Color]::FromArgb(15, 17, 21)

$FontTitle   = New-Object Drawing.Font("Segoe UI", 13, [Drawing.FontStyle]::Bold)
$FontSub     = New-Object Drawing.Font("Segoe UI", 9, [Drawing.FontStyle]::Regular)
$FontBtn     = New-Object Drawing.Font("Segoe UI", 9.5, [Drawing.FontStyle]::Bold)
$FontList    = New-Object Drawing.Font("Segoe UI", 10, [Drawing.FontStyle]::Regular)
$FontLog     = New-Object Drawing.Font("Consolas", 9.5, [Drawing.FontStyle]::Regular)

function Ask($text) {
    return ([Windows.Forms.MessageBox]::Show($text, $ShopName, "YesNo", "Question") -eq "Yes")
}

function Say($text, [Windows.Forms.MessageBoxIcon]$icon = "Information") {
    [void][Windows.Forms.MessageBox]::Show($text, $ShopName, "OK", $icon)
}

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($id)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# 1. ตรวจสอบสิทธิ์ Administrator
if (-not (Test-IsAdmin)) {
    Say "ยังไม่ได้เปิดด้วยสิทธิ์ Administrator`nกรุณาคลิกขวาที่ PowerShell แล้วเลือก Run as administrator" "Warning"
    return
}

# 2. หน้าต่าง Login แบบซ่อนรหัสผ่าน
function Show-LoginDialog {
    $lf = New-Object Windows.Forms.Form -Property @{
        Text            = "เข้าสู่ระบบ - $ShopName"
        Width           = 360
        Height          = 190
        StartPosition   = "CenterScreen"
        FormBorderStyle = "FixedDialog"
        MaximizeBox     = $false
        MinimizeBox     = $false
        BackColor       = $C_Bg
        ForeColor       = $C_Text
    }

    $lbl = New-Object Windows.Forms.Label -Property @{
        Text      = "กรุณากรอกรหัสผ่านร้านเพื่อเข้าใช้งาน:"
        Left      = 20; Top = 20; Width = 300; Height = 22
        Font      = $FontSub; ForeColor = $C_Text
    }

    $txt = New-Object Windows.Forms.TextBox -Property @{
        Left         = 20; Top = 48; Width = 300; Height = 28
        Font         = $FontList
        PasswordChar = '*'
        BackColor    = $C_Panel
        ForeColor    = $C_Text
        BorderStyle  = "FixedSingle"
    }

    $btnOk = New-Object Windows.Forms.Button -Property @{
        Text      = "เข้าสู่ระบบ"
        Left      = 130; Top = 92; Width = 90; Height = 32
        FlatStyle = "Flat"; BackColor = $C_Accent; ForeColor = $C_Text; Font = $FontBtn
    }
    $btnOk.FlatAppearance.BorderSize = 0

    $btnCancel = New-Object Windows.Forms.Button -Property @{
        Text      = "ยกเลิก"
        Left      = 230; Top = 92; Width = 90; Height = 32
        FlatStyle = "Flat"; BackColor = $C_Secondary; ForeColor = $C_Text; Font = $FontBtn
    }
    $btnCancel.FlatAppearance.BorderSize = 0

    $lf.Controls.AddRange(@($lbl, $txt, $btnOk, $btnCancel))
    $lf.AcceptButton = $btnOk
    $lf.CancelButton = $btnCancel

    $script:EnteredPass = $null
    $btnOk.Add_Click({
        $script:EnteredPass = $txt.Text
        $lf.DialogResult = "OK"
        $lf.Close()
    })
    $btnCancel.Add_Click({
        $lf.DialogResult = "Cancel"
        $lf.Close()
    })

    if ($lf.ShowDialog() -ne "OK") { return $false }
    if ([string]::IsNullOrEmpty($script:EnteredPass) -or ($script:EnteredPass -cne $ShopPassword)) {
        Say "รหัสผ่านไม่ถูกต้อง" "Error"
        return $false
    }
    return $true
}

if (-not (Show-LoginDialog)) { return }

# 3. หน้าต่างหลัก (Main Dashboard)
$form = New-Object Windows.Forms.Form -Property @{
    Text            = "$ShopName (Administrator)"
    Width           = 820
    Height          = 660
    StartPosition   = "CenterScreen"
    FormBorderStyle = "FixedDialog"
    MaximizeBox     = $false
    BackColor       = $C_Bg
    ForeColor       = $C_Text
}

# แถบ Header ด้านบน
$pnlHeader = New-Object Windows.Forms.Panel -Property @{
    Left = 0; Top = 0; Width = 820; Height = 58; BackColor = $C_Header
}
$lblTitle = New-Object Windows.Forms.Label -Property @{
    Text = "🛠  $ShopName"; Left = 18; Top = 10; Width = 500; Height = 24
    Font = $FontTitle; ForeColor = $C_Text
}
$lblSub = New-Object Windows.Forms.Label -Property @{
    Text = "เครื่องมือตรวจเช็กสเปก วิเคราะห์อาการเบื้องต้น และซ่อมบำรุงระบบ Windows"; Left = 20; Top = 35; Width = 560; Height = 18
    Font = $FontSub; ForeColor = $C_SubText
}
$lblAdminBadge = New-Object Windows.Forms.Label -Property @{
    Text = "● ADMIN MODE"; Left = 670; Top = 20; Width = 120; Height = 20
    Font = $FontBtn; ForeColor = $C_Success; TextAlign = "MiddleRight"
}
$pnlHeader.Controls.AddRange(@($lblTitle, $lblSub, $lblAdminBadge))
$form.Controls.Add($pnlHeader)

function New-FlatButton($text, $left, $top, $width, $height, $bgColor, $action) {
    $b = New-Object Windows.Forms.Button -Property @{
        Text      = $text
        Left      = $left
        Top       = $top
        Width     = $width
        Height    = $height
        FlatStyle = "Flat"
        BackColor = $bgColor
        ForeColor = $C_Text
        Font      = $FontBtn
        Cursor    = "Hand"
    }
    $b.FlatAppearance.BorderSize = 0
    $b.Add_Click($action)
    $form.Controls.Add($b)
    return $b
}

# แถวปุ่มการทำงานหลัก (4 ปุ่ม)
$btnCheck = New-FlatButton "1. เช็กสเปก & สุขภาพเครื่อง" 18 72 190 42 $C_Accent {}
$btnScan  = New-FlatButton "2. ตรวจหาอาการอัตโนมัติ" 216 72 190 42 $C_Warning {}
$btnPay   = New-FlatButton "3. คิดเงิน / แสดง QR" 414 72 185 42 $C_Secondary {}
$btnFix   = New-FlatButton "4. เริ่มซ่อมหมวดที่เลือก" 607 72 185 42 $C_Success {}

# กล่องรายการหมวดซ่อม (ซ้าย)
$lblListTitle = New-Object Windows.Forms.Label -Property @{
    Text = "รายการบำรุงรักษาและแก้ไขปัญหา (ติ๊กเลือกได้หลายรายการ)"; Left = 18; Top = 126; Width = 420; Height = 20
    Font = $FontBtn; ForeColor = $C_Text
}
$form.Controls.Add($lblListTitle)

$btnSelectAll = New-FlatButton "เลือกทั้งหมด" 610 122 88 24 $C_Secondary {}
$btnClearAll  = New-FlatButton "ล้างที่เลือก" 704 122 88 24 $C_Secondary {}

$list = New-Object Windows.Forms.CheckedListBox -Property @{
    Left         = 18
    Top          = 150
    Width        = 774
    Height       = 155
    CheckOnClick = $true
    BackColor    = $C_Panel
    ForeColor    = $C_Text
    Font         = $FontList
    BorderStyle  = "FixedSingle"
}
$form.Controls.Add($list)

# แถบ Log & ปุ่มบันทึกรายงาน
$lblLogTitle = New-Object Windows.Forms.Label -Property @{
    Text = "บันทึกการทำงานและผลตรวจเช็ก (Console Log)"; Left = 18; Top = 316; Width = 400; Height = 20
    Font = $FontBtn; ForeColor = $C_Text
}
$form.Controls.Add($lblLogTitle)

$btnSaveLog = New-FlatButton "บันทึกรายงาน (.txt)" 570 312 130 24 $C_Secondary {}
$btnClearLog = New-FlatButton "ล้างหน้าจอ" 706 312 86 24 $C_Secondary {}

$log = New-Object Windows.Forms.TextBox -Property @{
    Multiline   = $true
    ReadOnly    = $true
    ScrollBars  = "Vertical"
    Left        = 18
    Top         = 340
    Width       = 774
    Height      = 235
    BackColor   = $C_Console
    ForeColor   = [Drawing.Color]::FromArgb(209, 213, 219)
    Font        = $FontLog
    BorderStyle = "FixedSingle"
}
$form.Controls.Add($log)

# แถบสถานะและ Progress Bar ด้านล่าง
$progress = New-Object Windows.Forms.ProgressBar -Property @{
    Left = 18; Top = 585; Width = 540; Height = 18; Style = "Continuous"
}
$lblStatus = New-Object Windows.Forms.Label -Property @{
    Text = "สถานะ: พร้อมใช้งาน"; Left = 568; Top = 584; Width = 224; Height = 20
    Font = $FontSub; ForeColor = $C_SubText; TextAlign = "MiddleRight"
}
$form.Controls.AddRange(@($progress, $lblStatus))

function Write-Log($t) {
    $stamp = (Get-Date).ToString("HH:mm:ss")
    $log.AppendText("[$stamp] $t`r`n")
    $log.SelectionStart = $log.Text.Length
    $log.ScrollToCaret()
    [Windows.Forms.Application]::DoEvents()
}

function Set-Busy([bool]$busy, [string]$statusText = "พร้อมใช้งาน") {
    $btnCheck.Enabled = -not $busy
    $btnScan.Enabled  = -not $busy
    $btnPay.Enabled   = -not $busy
    $btnFix.Enabled   = -not $busy
    $list.Enabled     = -not $busy
    $lblStatus.Text   = "สถานะ: $statusText"
    [Windows.Forms.Application]::DoEvents()
}

# รายการงานซ่อมทั้งหมด
$fix = [ordered]@{
    "1. ล้างไฟล์ขยะและแคชชั่วคราว (Temp / Windows Update Cache)" = {
        Get-ChildItem $env:TEMP -File -Recurse -EA SilentlyContinue | Remove-Item -Force -EA SilentlyContinue
        Get-ChildItem "C:\Windows\Temp" -File -Recurse -EA SilentlyContinue | Remove-Item -Force -EA SilentlyContinue
    }
    "2. ซ่อมแซมไฟล์ระบบ Windows เสียหาย (DISM + SFC)" = {
        Write-Log "   -> กำลังรัน DISM RestoreHealth (อาจใช้เวลา 2-5 นาที)..."
        DISM /Online /Cleanup-Image /RestoreHealth | Out-Null
        Write-Log "   -> DISM เสร็จสิ้น (ExitCode: $LASTEXITCODE)"
        Write-Log "   -> กำลังรัน SFC /scannow..."
        sfc /scannow | Out-Null
        Write-Log "   -> SFC เสร็จสิ้น (ExitCode: $LASTEXITCODE)"
    }
    "3. รีเซ็ตระบบอินเทอร์เน็ตและล้างค่า DNS (Flush DNS / Winsock)" = {
        ipconfig /flushdns | Out-Null
        netsh winsock reset | Out-Null
        Write-Log "   -> รีเซ็ต DNS และ Winsock เรียบร้อย"
    }
    "4. รีสตาร์ตระบบคิวงานเครื่องพิมพ์ค้าง (Print Spooler)" = {
        Stop-Service Spooler -Force -EA SilentlyContinue
        Get-ChildItem "C:\Windows\System32\spool\PRINTERS\*" -EA SilentlyContinue | Remove-Item -Force -EA SilentlyContinue
        Start-Service Spooler -EA SilentlyContinue
        Write-Log "   -> ล้างคิวพิมพ์และเริ่มบริการ Spooler ใหม่แล้ว"
    }
    "5. สแกนมัลแวร์และไวรัสเบื้องต้น (Windows Defender Quick Scan)" = {
        Start-MpScan -ScanType QuickScan
        Write-Log "   -> สแกนไวรัสเสร็จสิ้น"
    }
}

foreach ($k in $fix.Keys) {
    [void]$list.Items.Add($k, $false)
}

$btnSelectAll.Add_Click({
    for ($i = 0; $i -lt $list.Items.Count; $i++) { $list.SetItemChecked($i, $true) }
})
$btnClearAll.Add_Click({
    for ($i = 0; $i -lt $list.Items.Count; $i++) { $list.SetItemChecked($i, $false) }
})
$btnClearLog.Add_Click({ $log.Clear() })

$btnSaveLog.Add_Click({
    if ([string]::IsNullOrWhiteSpace($log.Text)) { Say "ยังไม่มีข้อมูลในหน้าจอ Log"; return }
    $sfd = New-Object Windows.Forms.SaveFileDialog -Property @{
        Filter   = "Text Files (*.txt)|*.txt"
        FileName = "Report_$($env:COMPUTERNAME)_$(Get-Date -Format 'yyyyMMdd_HHmm').txt"
    }
    if ($sfd.ShowDialog() -eq "OK") {
        $log.Text | Out-File -FilePath $sfd.FileName -Encoding UTF8
        Say "บันทึกรายงานเรียบร้อยที่:`n$($sfd.FileName)"
    }
})

# ปุ่ม 1: เช็กสเปกเครื่อง
$btnCheck.Add_Click({
    Set-Busy $true "กำลังอ่านข้อมูลฮาร์ดแวร์..."
    $progress.Value = 20
    Write-Log "================ รายงานข้อมูลเครื่อง ($env:COMPUTERNAME) ================"
    try {
        $os  = Get-CimInstance Win32_OperatingSystem
        $cs  = Get-CimInstance Win32_ComputerSystem
        $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
        $gpu = Get-CimInstance Win32_VideoController | Select-Object -First 1
        $bios = Get-CimInstance Win32_BIOS

        Write-Log "รุ่นเครื่อง: $($cs.Manufacturer) $($cs.Model) (S/N: $($bios.SerialNumber))"
        Write-Log "ระบบปฏิบัติการ: $($os.Caption) (Build $($os.BuildNumber))"
        Write-Log "ซีพียู (CPU): $($cpu.Name.Trim())"
        Write-Log "การ์ดจอ (GPU): $($gpu.Name)"
        Write-Log ("หน่วยความจำ (RAM): {0:N1} GB (คงเหลือพร้อมใช้ {1:N1} GB)" -f ($os.TotalVisibleMemorySize / 1MB), ($os.FreePhysicalMemory / 1MB))

        $progress.Value = 60
        Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | ForEach-Object {
            Write-Log ("ไดรฟ์ $($_.DeviceID) ว่าง {0:N1} GB จากทั้งหมด {1:N1} GB" -f ($_.FreeSpace / 1GB), ($_.Size / 1GB))
        }
        Get-PhysicalDisk -EA SilentlyContinue | ForEach-Object {
            Write-Log "สุขภาพดิสก์ [$($_.FriendlyName)]: $($_.HealthStatus) ($($_.MediaType))"
        }

        $bat = Get-CimInstance Win32_Battery -EA SilentlyContinue
        if ($bat) {
            Write-Log "แบตเตอรี่: คงเหลือ $($bat.EstimatedChargeRemaining)% (สถานะ: $($bat.Status))"
        }
    }
    catch {
        Write-Log "เกิดข้อผิดพลาดระหว่างเช็กสเปก: $_"
    }
    $progress.Value = 100
    Write-Log "======================================================================"
    Set-Busy $false "เช็กสเปกเสร็จสิ้น"
})

# ปุ่ม 2: ตรวจหาอาการอัตโนมัติ
$btnScan.Add_Click({
    Set-Busy $true "กำลังวิเคราะห์อาการ..."
    $progress.Value = 15
    Write-Log "--- เริ่มวิเคราะห์ปัญหาเครื่องอัตโนมัติ ---"

    $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
    $lowDisk = ($d.Size -gt 0) -and (($d.FreeSpace / $d.Size) -lt 0.15)
    $progress.Value = 35

    $h = ""
    try { $h = DISM /Online /Cleanup-Image /CheckHealth 2>&1 | Out-String } catch {}
    $badSys = ($h -match "repairable")
    $progress.Value = 65

    $dnsOk = $false
    try { $null = Resolve-DnsName microsoft.com -EA Stop; $dnsOk = $true } catch {}
    $progress.Value = 85

    $hasPrintJob = $false
    try {
        foreach ($pr in (Get-Printer -EA Stop)) {
            if (Get-PrintJob -PrinterName $pr.Name -EA SilentlyContinue) { $hasPrintJob = $true; break }
        }
    } catch {}

    $results = @($lowDisk, $badSys, (-not $dnsOk), $hasPrintJob, $false)
    for ($i = 0; $i -lt $list.Items.Count; $i++) {
        $checked = [bool]$results[$i]
        $list.SetItemChecked($i, $checked)
        if ($checked) { Write-Log "ตรวจพบปัญหา -> $($list.Items[$i])" }
    }

    $progress.Value = 100
    Write-Log "วิเคราะห์เสร็จสิ้น (สามารถติ๊กเลือกหมวดซ่อมเพิ่มเติมได้เอง)"
    Set-Busy $false "วิเคราะห์เสร็จสิ้น"
})

# ปุ่ม 3: คิดเงิน / แสดง QR
$btnPay.Add_Click({
    $pf = New-Object Windows.Forms.Form -Property @{
        Text            = "คิดค่าบริการ"
        Width           = 320
        Height          = 175
        StartPosition   = "CenterParent"
        FormBorderStyle = "FixedDialog"
        MaximizeBox     = $false
        MinimizeBox     = $false
        BackColor       = $C_Bg
        ForeColor       = $C_Text
    }
    $lblP = New-Object Windows.Forms.Label -Property @{ Text = "กรอกยอดชำระ (บาท):"; Left = 20; Top = 18; Width = 260; Font = $FontSub }
    $txtP = New-Object Windows.Forms.TextBox -Property @{ Left = 20; Top = 44; Width = 260; Font = $FontTitle; BackColor = $C_Panel; ForeColor = $C_Text; BorderStyle = "FixedSingle" }
    $btnShowQr = New-Object Windows.Forms.Button -Property @{ Text = "แสดง QR รับเงิน"; Left = 150; Top = 88; Width = 130; Height = 32; FlatStyle = "Flat"; BackColor = $C_Success; ForeColor = $C_Text; Font = $FontBtn }
    $btnShowQr.FlatAppearance.BorderSize = 0
    $pf.Controls.AddRange(@($lblP, $txtP, $btnShowQr))
    $pf.AcceptButton = $btnShowQr

    $script:PayAmount = 0
    $btnShowQr.Add_Click({
        $val = 0.0
        if (-not [double]::TryParse($txtP.Text, [ref]$val) -or $val -le 0) {
            Say "กรุณากรอกจำนวนเงินที่ถูกต้อง" "Warning"
            return
        }
        $script:PayAmount = $val
        $pf.DialogResult = "OK"
        $pf.Close()
    })

    if ($pf.ShowDialog() -ne "OK") { return }

    $q = New-Object Windows.Forms.Form -Property @{
        Text          = "ยอดชำระ $($script:PayAmount.ToString('N2')) บาท (ได้รับเงินแล้วให้ปิดหน้าต่างนี้)"
        Width         = 440
        Height        = 500
        StartPosition = "CenterParent"
        BackColor     = $C_Bg
    }
    $img = New-Object Windows.Forms.PictureBox -Property @{ Dock = "Fill"; SizeMode = "Zoom" }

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
        Say "โหลดรูป QR ไม่สำเร็จ: $_" "Error"
        return
    }

    $q.Controls.Add($img)
    [void]$q.ShowDialog()
    if ($img.Image) { $img.Image.Dispose() }
    Write-Log ("รับชำระเงินเรียบร้อย ยอด {0:N2} บาท" -f $script:PayAmount)
})

# ปุ่ม 4: เริ่มซ่อมหมวดที่เลือก
$btnFix.Add_Click({
    $picked = @($list.CheckedItems)
    if ($picked.Count -eq 0) {
        Say "กรุณากด '2. ตรวจหาอาการอัตโนมัติ' หรือติ๊กเลือกหมวดที่ต้องการซ่อมก่อน" "Warning"
        return
    }

    $confirmMsg = "ยืนยันการเริ่มซ่อมบำรุง (ลูกค้ายินยอมและสำรองข้อมูลแล้ว):`n`n- " + ($picked -join "`n- ")
    if (-not (Ask $confirmMsg)) { return }

    Set-Busy $true "กำลังดำเนินการซ่อม..."
    $progress.Value = 0
    $step = [math]::Floor(100 / $picked.Count)

    foreach ($c in $picked) {
        Write-Log "▶ กำลังดำเนินการ: $c"
        try {
            & $fix[$c]
            Write-Log "✔ เสร็จสิ้น: $c"
        }
        catch {
            Write-Log "✖ ไม่สำเร็จ: $c ($($_))"
        }
        $progress.Value = [math]::Min(100, $progress.Value + $step)
    }

    $progress.Value = 100
    Set-Busy $false "ซ่อมบำรุงเสร็จสิ้น"

    if (Ask "ดำเนินการซ่อมเสร็จสิ้นแล้ว ต้องการรีสตาร์ตเครื่องทันทีหรือไม่?") {
        Restart-Computer -Force
    }
})

Write-Log "เข้าสู่ระบบสำเร็จ พร้อมให้บริการ ($ShopName)"
[void]$form.ShowDialog()
