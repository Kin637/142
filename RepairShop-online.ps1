# บันทึกไฟล์นี้เป็น UTF-8 with BOM เพื่อรองรับตัวอักษรภาษาไทยใน Windows PowerShell
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

# ================= ตั้งค่าร้านขนาดใหญ่ =================
$ShopBrand    = "PROTECH SERVICE CENTER"
$ShopName     = "ศูนย์ตรวจเช็กและซ่อมบำรุงคอมพิวเตอร์ครบวงจร"
$ShopPhone    = "โทร. 08x-xxx-xxxx"
$ShopPassword = "s"   # เปลี่ยนรหัสร้านตรงนี้
$QrPath       = "https://raw.githubusercontent.com/USERNAME/REPO/main/qr.png" # ลิงก์รูป QR หรือพาธไฟล์ในเครื่อง เช่น C:\Shop\qr.png

$BaseRoot = if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) { $PSScriptRoot } else { $PWD.Path }
if ([string]::IsNullOrWhiteSpace($BaseRoot)) { $BaseRoot = $env:TEMP }
$DataDir    = Join-Path -Path $BaseRoot -ChildPath "ShopRecords"
if (-not (Test-Path -LiteralPath $DataDir)) { New-Item -Path $DataDir -ItemType Directory -Force | Out-Null }
$HistoryCsv = Join-Path -Path $DataDir -ChildPath "jobs_history.csv"
# ========================================================

# โทนสี UI
$C_Bg        = [Drawing.Color]::FromArgb(20, 23, 29)
$C_Panel     = [Drawing.Color]::FromArgb(30, 34, 43)
$C_Card      = [Drawing.Color]::FromArgb(38, 43, 54)
$C_Header    = [Drawing.Color]::FromArgb(15, 17, 22)
$C_Accent    = [Drawing.Color]::FromArgb(59, 130, 246)
$C_Success   = [Drawing.Color]::FromArgb(16, 185, 129)
$C_Warning   = [Drawing.Color]::FromArgb(245, 158, 11)
$C_Danger    = [Drawing.Color]::FromArgb(239, 68, 68)
$C_Secondary = [Drawing.Color]::FromArgb(55, 65, 81)
$C_Text      = [Drawing.Color]::FromArgb(243, 244, 246)
$C_SubText   = [Drawing.Color]::FromArgb(156, 163, 175)
$C_Console   = [Drawing.Color]::FromArgb(12, 14, 18)

$F_Title     = New-Object Drawing.Font("Segoe UI", 13.5, [Drawing.FontStyle]::Bold)
$F_SecTitle  = New-Object Drawing.Font("Segoe UI", 10.5, [Drawing.FontStyle]::Bold)
$F_Sub       = New-Object Drawing.Font("Segoe UI", 9, [Drawing.FontStyle]::Regular)
$F_Btn       = New-Object Drawing.Font("Segoe UI", 9.5, [Drawing.FontStyle]::Bold)
$F_SmallBtn  = New-Object Drawing.Font("Segoe UI", 8.5, [Drawing.FontStyle]::Bold)
$F_Input     = New-Object Drawing.Font("Segoe UI", 9.5, [Drawing.FontStyle]::Regular)
$F_Log       = New-Object Drawing.Font("Consolas", 9.5, [Drawing.FontStyle]::Regular)

function Ask($text) {
    return ([Windows.Forms.MessageBox]::Show($text, $ShopBrand, "YesNo", "Question") -eq "Yes")
}
function Say($text, [Windows.Forms.MessageBoxIcon]$icon = "Information") {
    [void][Windows.Forms.MessageBox]::Show($text, $ShopBrand, "OK", $icon)
}
function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($id)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-IsAdmin)) {
    Say "กรุณาเปิด PowerShell แบบ Run as administrator ก่อนใช้งานระบบ" "Warning"
    return
}

# หน้าต่าง Login
function Show-LoginDialog {
    $lf = New-Object Windows.Forms.Form -Property @{
        Text = "เข้าสู่ระบบเจ้าหน้าที่ - $ShopBrand"; Width = 370; Height = 195
        StartPosition = "CenterScreen"; FormBorderStyle = "FixedDialog"
        MaximizeBox = $false; MinimizeBox = $false; BackColor = $C_Bg; ForeColor = $C_Text
    }
    $lbl = New-Object Windows.Forms.Label -Property @{ Text = "รหัสผ่านเข้าใช้งานระบบร้าน:"; Left = 22; Top = 20; Width = 310; Font = $F_Sub }
    $txt = New-Object Windows.Forms.TextBox -Property @{
        Left = 22; Top = 48; Width = 310; Height = 28; Font = $F_Input; PasswordChar = '*'
        BackColor = $C_Panel; ForeColor = $C_Text; BorderStyle = "FixedSingle"
    }
    $btnOk = New-Object Windows.Forms.Button -Property @{
        Text = "เข้าสู่ระบบ"; Left = 142; Top = 95; Width = 92; Height = 34
        FlatStyle = "Flat"; BackColor = $C_Accent; ForeColor = $C_Text; Font = $F_Btn
    }
    $btnOk.FlatAppearance.BorderSize = 0
    $btnCancel = New-Object Windows.Forms.Button -Property @{
        Text = "ออก"; Left = 240; Top = 95; Width = 92; Height = 34
        FlatStyle = "Flat"; BackColor = $C_Secondary; ForeColor = $C_Text; Font = $F_Btn
    }
    $btnCancel.FlatAppearance.BorderSize = 0
    $lf.Controls.AddRange(@($lbl, $txt, $btnOk, $btnCancel))
    $lf.AcceptButton = $btnOk; $lf.CancelButton = $btnCancel

    $script:PassIn = $null
    $btnOk.Add_Click({ $script:PassIn = $txt.Text; $lf.DialogResult = "OK"; $lf.Close() })
    $btnCancel.Add_Click({ $lf.DialogResult = "Cancel"; $lf.Close() })

    if ($lf.ShowDialog() -ne "OK") { return $false }
    if ([string]::IsNullOrEmpty($script:PassIn) -or ($script:PassIn -cne $ShopPassword)) {
        Say "รหัสผ่านไม่ถูกต้อง" "Error"
        return $false
    }
    return $true
}

if (-not (Show-LoginDialog)) { return }

# หน้าต่างหลัก
$form = New-Object Windows.Forms.Form -Property @{
    Text = "$ShopBrand — $ShopName"; Width = 960; Height = 730
    StartPosition = "CenterScreen"; FormBorderStyle = "FixedDialog"
    MaximizeBox = $false; BackColor = $C_Bg; ForeColor = $C_Text
}

# Header
$pnlTop = New-Object Windows.Forms.Panel -Property @{ Left = 0; Top = 0; Width = 960; Height = 60; BackColor = $C_Header }
$lblBrand = New-Object Windows.Forms.Label -Property @{ Text = "⚡ $ShopBrand"; Left = 18; Top = 8; Width = 420; Height = 24; Font = $F_Title; ForeColor = $C_Text }
$lblDesc = New-Object Windows.Forms.Label -Property @{ Text = "$ShopName  |  $ShopPhone  |  ที่เก็บเอกสาร: $DataDir"; Left = 20; Top = 34; Width = 720; Height = 18; Font = $F_Sub; ForeColor = $C_SubText }
$lblAdmin = New-Object Windows.Forms.Label -Property @{ Text = "● ADMIN PRIVILEGED"; Left = 775; Top = 20; Width = 160; Height = 22; Font = $F_Btn; ForeColor = $C_Success; TextAlign = "MiddleRight" }
$pnlTop.Controls.AddRange(@($lblBrand, $lblDesc, $lblAdmin))
$form.Controls.Add($pnlTop)

# TabControl
$tabs = New-Object Windows.Forms.TabControl -Property @{
    Left = 14; Top = 68; Width = 928; Height = 365; Font = $F_Btn
}
$tab1 = New-Object Windows.Forms.TabPage -Property @{ Text = "1. ตรวจเช็ก & วิเคราะห์อาการ"; BackColor = $C_Panel; ForeColor = $C_Text }
$tab2 = New-Object Windows.Forms.TabPage -Property @{ Text = "2. ศูนย์ซ่อม & ปรับแต่งระบบ"; BackColor = $C_Panel; ForeColor = $C_Text }
$tab3 = New-Object Windows.Forms.TabPage -Property @{ Text = "3. รับงาน / คิดเงิน / ออกบิล"; BackColor = $C_Panel; ForeColor = $C_Text }
$tab4 = New-Object Windows.Forms.TabPage -Property @{ Text = "4. ประวัติงาน & เครื่องมือด่วน"; BackColor = $C_Panel; ForeColor = $C_Text }
$tabs.Controls.AddRange(@($tab1, $tab2, $tab3, $tab4))
$form.Controls.Add($tabs)

# Console Log ด้านล่าง (แสดงร่วมทุก Tab)
$lblLog = New-Object Windows.Forms.Label -Property @{ Text = "บันทึกผลการทำงาน / รายงานระบบ (Live Log)"; Left = 16; Top = 440; Width = 400; Height = 20; Font = $F_SecTitle; ForeColor = $C_Text }
$btnSaveLog = New-Object Windows.Forms.Button -Property @{ Text = "บันทึกรายงาน (.txt)"; Left = 670; Top = 437; Width = 145; Height = 26; FlatStyle = "Flat"; BackColor = $C_Secondary; ForeColor = $C_Text; Font = $F_SmallBtn; Cursor = "Hand" }
$btnClearLog = New-Object Windows.Forms.Button -Property @{ Text = "ล้าง Log"; Left = 822; Top = 437; Width = 118; Height = 26; FlatStyle = "Flat"; BackColor = $C_Secondary; ForeColor = $C_Text; Font = $F_SmallBtn; Cursor = "Hand" }
$btnSaveLog.FlatAppearance.BorderSize = 0; $btnClearLog.FlatAppearance.BorderSize = 0

$log = New-Object Windows.Forms.TextBox -Property @{
    Multiline = $true; ReadOnly = $true; ScrollBars = "Vertical"
    Left = 16; Top = 466; Width = 924; Height = 185
    BackColor = $C_Console; ForeColor = [Drawing.Color]::FromArgb(209, 213, 219)
    Font = $F_Log; BorderStyle = "FixedSingle"
}

$progress = New-Object Windows.Forms.ProgressBar -Property @{ Left = 16; Top = 659; Width = 660; Height = 18; Style = "Continuous" }
$lblStatus = New-Object Windows.Forms.Label -Property @{ Text = "สถานะ: พร้อมใช้งาน"; Left = 686; Top = 658; Width = 254; Height = 20; Font = $F_Sub; ForeColor = $C_SubText; TextAlign = "MiddleRight" }

$form.Controls.AddRange(@($lblLog, $btnSaveLog, $btnClearLog, $log, $progress, $lblStatus))

function Write-Log($t) {
    $stamp = (Get-Date).ToString("HH:mm:ss")
    $log.AppendText("[$stamp] $t`r`n")
    $log.SelectionStart = $log.Text.Length
    $log.ScrollToCaret()
    [Windows.Forms.Application]::DoEvents()
}

function Set-Busy([bool]$busy, [string]$status = "พร้อมใช้งาน") {
    $tabs.Enabled = -not $busy
    $btnSaveLog.Enabled = -not $busy
    $btnClearLog.Enabled = -not $busy
    $lblStatus.Text = "สถานะ: $status"
    [Windows.Forms.Application]::DoEvents()
}

function Add-TabButton($parent, $text, $left, $top, $w, $h, $color, $fn) {
    $b = New-Object Windows.Forms.Button -Property @{
        Text = $text; Left = $left; Top = $top; Width = $w; Height = $h
        FlatStyle = "Flat"; BackColor = $color; ForeColor = $C_Text; Font = $F_Btn; Cursor = "Hand"
    }
    $b.FlatAppearance.BorderSize = 0
    $b.Add_Click($fn)
    $parent.Controls.Add($b)
    return $b
}

# ==================== TAB 1: ตรวจเช็ก & วิเคราะห์อาการ ====================
$null = Add-TabButton $tab1 "เช็กสเปก & ฮาร์ดแวร์" 16 16 210 40 $C_Accent {
    Set-Busy $true "กำลังตรวจสเปกเครื่อง..."
    $progress.Value = 25
    Write-Log "==================== ข้อมูลฮาร์ดแวร์และระบบ ($env:COMPUTERNAME) ===================="
    try {
        $os   = Get-CimInstance Win32_OperatingSystem
        $cs   = Get-CimInstance Win32_ComputerSystem
        $cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
        $bios = Get-CimInstance Win32_BIOS
        $gpus = Get-CimInstance Win32_VideoController

        Write-Log "รุ่นเครื่อง: $($cs.Manufacturer) $($cs.Model) | Serial: $($bios.SerialNumber)"
        Write-Log "ระบบปฏิบัติการ: $($os.Caption) (Build $($os.BuildNumber))"
        Write-Log "CPU: $($cpu.Name.Trim()) ($($cpu.NumberOfCores) Cores / $($cpu.NumberOfLogicalProcessors) Threads)"
        foreach ($g in $gpus) { Write-Log "GPU: $($g.Name) | Driver: $($g.DriverVersion)" }
        Write-Log ("RAM: {0:N1} GB (ว่างพร้อมใช้ {1:N1} GB)" -f ($os.TotalVisibleMemorySize / 1MB), ($os.FreePhysicalMemory / 1MB))

        $progress.Value = 65
        Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | ForEach-Object {
            Write-Log ("ไดรฟ์ $($_.DeviceID) ว่าง {0:N1} / {1:N1} GB" -f ($_.FreeSpace / 1GB), ($_.Size / 1GB))
        }
        Get-PhysicalDisk -EA SilentlyContinue | ForEach-Object {
            Write-Log "ดิสก์ [$($_.FriendlyName)]: สุขภาพ=$($_.HealthStatus) | ประเภท=$($_.MediaType) | ขนาด=$([math]::Round($_.Size/1GB,0)) GB"
        }

        $bat = Get-CimInstance Win32_Battery -EA SilentlyContinue
        if ($bat) { Write-Log "แบตเตอรี่: $($bat.EstimatedChargeRemaining)% (สถานะ: $($bat.Status))" }

        $ip = (Get-NetIPAddress -AddressFamily IPv4 -EA SilentlyContinue | Where-Object { $_.IPAddress -notlike "127.*" -and $_.InterfaceAlias -notlike "*Loopback*" } | Select-Object -First 1).IPAddress
        if ($ip) { Write-Log "IPv4 ปัจจุบัน: $ip" }
    } catch { Write-Log "ผิดพลาดระหว่างเช็กสเปก: $_" }
    $progress.Value = 100
    Write-Log "=================================================================================="
    Set-Busy $false "เช็กสเปกเสร็จสิ้น"
}

$null = Add-TabButton $tab1 "เช็กโปรแกรมติดตั้ง & Startup" 238 16 225 40 $C_Secondary {
    Set-Busy $true "กำลังตรวจสอบ Startup และซอฟต์แวร์..."
    $progress.Value = 40
    Write-Log "--- รายการโปรแกรมที่เปิดพร้อมเครื่อง (Startup) ---"
    Get-CimInstance Win32_StartupCommand -EA SilentlyContinue | ForEach-Object {
        Write-Log " [Startup] $($_.Name) -> $($_.Command)"
    }
    $progress.Value = 80
    Write-Log "--- รายการซอฟต์แวร์ที่ติดตั้งในเครื่อง ---"
    $apps = Get-ItemProperty "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
                            "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*" -EA SilentlyContinue |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_.DisplayName) } |
            Sort-Object DisplayName -Unique
    foreach ($a in $apps) { Write-Log " [App] $($a.DisplayName) ($($a.DisplayVersion))" }
    $progress.Value = 100
    Set-Busy $false "ดึงรายการโปรแกรมเสร็จสิ้น"
}

$null = Add-TabButton $tab1 "เช็กความปลอดภัย & เครือข่าย" 475 16 225 40 $C_Secondary {
    Set-Busy $true "กำลังตรวจความปลอดภัยและเครือข่าย..."
    $progress.Value = 50
    try {
        $mp = Get-MpComputerStatus -EA Stop
        Write-Log "Windows Defender: RealTimeProtection=$($mp.RealTimeProtectionEnabled) | AntivirusEnabled=$($mp.AntivirusEnabled)"
    } catch { Write-Log "Windows Defender: ไม่สามารถอ่านสถานะได้" }

    Get-NetFirewallProfile -EA SilentlyContinue | ForEach-Object {
        Write-Log "Firewall [$($_.Name)]: Enabled=$($_.Enabled)"
    }
    $dnsOk = $false
    try { $null = Resolve-DnsName microsoft.com -EA Stop; $dnsOk = $true } catch {}
    Write-Log "การเชื่อมต่อ DNS (microsoft.com): $(if ($dnsOk) {'ปกติ'} else {'มีปัญหา'})"
    $progress.Value = 100
    Set-Busy $false "ตรวจความปลอดภัยเสร็จสิ้น"
}

$null = Add-TabButton $tab1 "วิเคราะห์อาการอัตโนมัติ" 712 16 194 40 $C_Warning {
    Set-Busy $true "กำลังวิเคราะห์อาการเบื้องต้น..."
    $progress.Value = 20
    Write-Log "--- เริ่มสแกนหาอาการอัตโนมัติ ---"
    $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
    $lowDisk = ($d.Size -gt 0) -and (($d.FreeSpace / $d.Size) -lt 0.15)
    $progress.Value = 50

    $h = ""
    try { $h = DISM /Online /Cleanup-Image /CheckHealth 2>&1 | Out-String } catch {}
    $badSys = ($h -match "repairable")
    $progress.Value = 75

    $dnsOk = $false
    try { $null = Resolve-DnsName microsoft.com -EA Stop; $dnsOk = $true } catch {}

    $hasPrintJob = $false
    try {
        foreach ($pr in (Get-Printer -EA Stop)) {
            if (Get-PrintJob -PrinterName $pr.Name -EA SilentlyContinue) { $hasPrintJob = $true; break }
        }
    } catch {}

    $autoMap = @{
        0 = $lowDisk
        1 = $false
        2 = $badSys
        3 = (-not $dnsOk)
        4 = $hasPrintJob
    }
    for ($i = 0; $i -lt $list.Items.Count; $i++) {
        $mark = [bool]$autoMap[$i]
        $list.SetItemChecked($i, $mark)
        if ($mark) { Write-Log "พบอาการแนะนำให้ซ่อม -> $($list.Items[$i])" }
    }
    $progress.Value = 100
    Write-Log "วิเคราะห์เสร็จสิ้น สามารถสลับไปที่ Tab 2 เพื่อเริ่มซ่อมได้ทันที"
    Set-Busy $false "วิเคราะห์เสร็จสิ้น"
}

$lblTab1Hint = New-Object Windows.Forms.Label -Property @{
    Text = "คำแนะนำ: กด 'ตรวจเช็กสเปก & ฮาร์ดแวร์' เพื่อดูข้อมูลเครื่องก่อนรับงาน หรือกด 'วิเคราะห์อาการอัตโนมัติ' เพื่อให้ระบบติ๊กหมวดซ่อมที่พบให้"
    Left = 16; Top = 72; Width = 880; Height = 24; Font = $F_Sub; ForeColor = $C_SubText
}
$tab1.Controls.Add($lblTab1Hint)

# ==================== TAB 2: ศูนย์ซ่อม & ปรับแต่งระบบ ====================
$list = New-Object Windows.Forms.CheckedListBox -Property @{
    Left = 16; Top = 14; Width = 888; Height = 205
    CheckOnClick = $true; BackColor = $C_Card; ForeColor = $C_Text
    Font = $F_Input; BorderStyle = "FixedSingle"
}
$tab2.Controls.Add($list)

$fix = [ordered]@{
    "ล้างไฟล์ขยะ Temp ของผู้ใช้และระบบ (Temp / Prefetch)" = {
        Get-ChildItem $env:TEMP -File -Recurse -EA SilentlyContinue | Remove-Item -Force -EA SilentlyContinue
        Get-ChildItem "C:\Windows\Temp" -File -Recurse -EA SilentlyContinue | Remove-Item -Force -EA SilentlyContinue
    }
    "ล้างแคช Windows Update ที่ค้าง (SoftwareDistribution Download)" = {
        Stop-Service wuauserv -Force -EA SilentlyContinue
        Get-ChildItem "C:\Windows\SoftwareDistribution\Download\*" -Recurse -EA SilentlyContinue | Remove-Item -Force -EA SilentlyContinue
        Start-Service wuauserv -EA SilentlyContinue
    }
    "ซ่อมแซมไฟล์ระบบ Windows (DISM RestoreHealth + SFC /scannow)" = {
        Write-Log "   -> กำลังรัน DISM RestoreHealth..."
        DISM /Online /Cleanup-Image /RestoreHealth | Out-Null
        Write-Log "   -> DISM ExitCode: $LASTEXITCODE"
        Write-Log "   -> กำลังรัน SFC /scannow..."
        sfc /scannow | Out-Null
        Write-Log "   -> SFC ExitCode: $LASTEXITCODE"
    }
    "รีเซ็ตระบบเครือข่ายและ DNS (FlushDNS + Winsock + IP Reset)" = {
        ipconfig /flushdns | Out-Null
        netsh winsock reset | Out-Null
        netsh int ip reset | Out-Null
        Write-Log "   -> รีเซ็ตระบบเครือข่ายเรียบร้อย"
    }
    "รีสตาร์ตบริการเครื่องพิมพ์และล้างคิวงานค้าง (Print Spooler)" = {
        Stop-Service Spooler -Force -EA SilentlyContinue
        Get-ChildItem "C:\Windows\System32\spool\PRINTERS\*" -EA SilentlyContinue | Remove-Item -Force -EA SilentlyContinue
        Start-Service Spooler -EA SilentlyContinue
    }
    "สร้างจุดคืนค่าระบบ Windows (System Restore Point)" = {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -EA SilentlyContinue
        Checkpoint-Computer -Description "RepairShop-BeforeFix" -RestorePointType "MODIFY_SETTINGS" -EA Stop | Out-Null
        Write-Log "   -> สร้าง System Restore Point สำเร็จ"
    }
    "ปรับโหมดพลังงานเป็น High Performance (ประสิทธิภาพสูงสุด)" = {
        powercfg /setactive SCHEME_MIN | Out-Null
        Write-Log "   -> ตั้งค่า Power Plan เรียบร้อย"
    }
    "สแกนไวรัสและมัลแวร์ด่วน (Windows Defender QuickScan)" = {
        Start-MpScan -ScanType QuickScan
    }
}

foreach ($k in $fix.Keys) { [void]$list.Items.Add($k, $false) }

$null = Add-TabButton $tab2 "เลือกทั้งหมด" 16 230 120 34 $C_Secondary {
    for ($i = 0; $i -lt $list.Items.Count; $i++) { $list.SetItemChecked($i, $true) }
}
$null = Add-TabButton $tab2 "ล้างที่เลือก" 144 230 120 34 $C_Secondary {
    for ($i = 0; $i -lt $list.Items.Count; $i++) { $list.SetItemChecked($i, $false) }
}
$null = Add-TabButton $tab2 "เริ่มซ่อมหมวดที่เลือก" 694 230 210 38 $C_Success {
    $picked = @($list.CheckedItems)
    if ($picked.Count -eq 0) { Say "กรุณาติ๊กเลือกหมวดที่ต้องการซ่อมก่อน" "Warning"; return }
    if (-not (Ask "ยืนยันการเริ่มซ่อมบำรุง (ลูกค้ายินยอมและสำรองข้อมูลแล้ว)?`n`n- " + ($picked -join "`n- "))) { return }

    Set-Busy $true "กำลังซ่อมบำรุงระบบ..."
    $progress.Value = 0
    $step = [math]::Max(1, [math]::Floor(100 / $picked.Count))

    foreach ($item in $picked) {
        Write-Log "▶ กำลังทำ: $item"
        try {
            & $fix[$item]
            Write-Log "✔ เสร็จสิ้น: $item"
        } catch {
            Write-Log "✖ ไม่สำเร็จ: $item -> $_"
        }
        $progress.Value = [math]::Min(100, $progress.Value + $step)
    }

    $progress.Value = 100
    Set-Busy $false "ซ่อมบำรุงเสร็จสิ้น"
    if (Ask "ซ่อมเสร็จสิ้นแล้ว ต้องการรีสตาร์ตเครื่องทันทีหรือไม่?") { Restart-Computer -Force }
}

# ==================== TAB 3: รับงาน / คิดเงิน / ออกบิล ====================
function New-FieldLabel($parent, $text, $l, $t, $w = 130) {
    $lb = New-Object Windows.Forms.Label -Property @{ Text = $text; Left = $l; Top = $t; Width = $w; Height = 22; Font = $F_Input; ForeColor = $C_Text }
    $parent.Controls.Add($lb)
}
function New-FieldBox($parent, $l, $t, $w, $h = 26, $multi = $false) {
    $tb = New-Object Windows.Forms.TextBox -Property @{
        Left = $l; Top = $t; Width = $w; Height = $h; Multiline = $multi
        Font = $F_Input; BackColor = $C_Card; ForeColor = $C_Text; BorderStyle = "FixedSingle"
    }
    $parent.Controls.Add($tb)
    return $tb
}

New-FieldLabel $tab3 "ชื่อลูกค้า:" 18 18 110
$txtCustName = New-FieldBox $tab3 130 16 240
New-FieldLabel $tab3 "เบอร์โทร:" 390 18 90
$txtCustPhone = New-FieldBox $tab3 485 16 180
New-FieldLabel $tab3 "ค่าบริการ (บาท):" 680 18 115
$txtPrice = New-FieldBox $tab3 795 16 105

New-FieldLabel $tab3 "อาการ / งานที่รับ:" 18 54 125
$txtSymptom = New-FieldBox $tab3 145 52 755 55 $true

$null = Add-TabButton $tab3 "แสดง QR รับเงิน" 18 124 185 40 $C_Accent {
    $amt = 0.0
    if (-not [double]::TryParse($txtPrice.Text, [ref]$amt) -or $amt -le 0) {
        Say "กรุณากรอกค่าบริการเป็นตัวเลขที่มากกว่า 0 ก่อน" "Warning"; return
    }
    $qf = New-Object Windows.Forms.Form -Property @{
        Text = "รับชำระเงิน $($amt.ToString('N2')) บาท ($ShopBrand)"; Width = 440; Height = 500
        StartPosition = "CenterParent"; BackColor = $C_Bg
    }
    $pb = New-Object Windows.Forms.PictureBox -Property @{ Dock = "Fill"; SizeMode = "Zoom" }
    try {
        if ($QrPath -match "^https?://") {
            $wc = New-Object System.Net.WebClient
            $bytes = $wc.DownloadData($QrPath)
            $ms = New-Object System.IO.MemoryStream(,$bytes)
            $pb.Image = [System.Drawing.Image]::FromStream($ms)
        } elseif (Test-Path -LiteralPath $QrPath) {
            $pb.Image = [System.Drawing.Image]::FromFile((Resolve-Path -LiteralPath $QrPath).Path)
        } else { throw "ไม่พบไฟล์หรือลิงก์ QR: $QrPath" }
    } catch { Say "โหลดรูป QR ไม่สำเร็จ: $_" "Error"; return }
    $qf.Controls.Add($pb)
    [void]$qf.ShowDialog()
    if ($pb.Image) { $pb.Image.Dispose() }
    Write-Log ("แสดง QR ยอด {0:N2} บาท (ลูกค้า: {1})" -f $amt, $txtCustName.Text)
}

$null = Add-TabButton $tab3 "ออกใบรับงาน & บันทึกลงระบบ" 216 124 265 40 $C_Success {
    $amt = 0.0
    [void][double]::TryParse($txtPrice.Text, [ref]$amt)
    $jobId = "JOB-" + (Get-Date -Format "yyyyMMdd-HHmmss")
    $nowStr = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
    $cust = if ([string]::IsNullOrWhiteSpace($txtCustName.Text)) { "ลูกค้าทั่วไป" } else { $txtCustName.Text.Trim() }
    $phone = $txtCustPhone.Text.Trim()
    $symp = if ([string]::IsNullOrWhiteSpace($txtSymptom.Text)) { "ตรวจเช็กและซ่อมบำรุงทั่วไป" } else { $txtSymptom.Text.Trim() }

    $recText = @"
==================================================
$ShopBrand - $ShopName
$ShopPhone
==================================================
เลขที่ใบงาน : $jobId
วัน-เวลา    : $nowStr
ชื่อเครื่อง  : $env:COMPUTERNAME
ชื่อลูกค้า   : $cust
เบอร์โทร    : $phone
อาการ/งาน   : $symp
ค่าบริการ    : $($amt.ToString('N2')) บาท
==================================================
"@
    $recFile = Join-Path -Path $DataDir -ChildPath "$jobId.txt"
    $recText | Out-File -FilePath $recFile -Encoding UTF8

    $row = [PSCustomObject]@{
        JobId     = $jobId
        DateTime  = $nowStr
        Computer  = $env:COMPUTERNAME
        Customer  = $cust
        Phone     = $phone
        Symptom   = $symp
        Price     = $amt
    }
    $row | Export-Csv -Path $HistoryCsv -Append -NoTypeInformation -Encoding UTF8
    Write-Log "ออกใบงาน $jobId สำเร็จ -> บันทึกไฟล์ที่ $recFile"
    Say "บันทึกใบงานเรียบร้อย`nเลขที่: $jobId`nไฟล์: $recFile"
}

$lblTab3Note = New-Object Windows.Forms.Label -Property @{
    Text = "หมายเหตุ: ใบรับงานและประวัติยอดรายการจะถูกบันทึกไว้ในโฟลเดอร์ $DataDir โดยอัตโนมัติ"
    Left = 18; Top = 184; Width = 880; Height = 24; Font = $F_Sub; ForeColor = $C_SubText
}
$tab3.Controls.Add($lblTab3Note)

# ==================== TAB 4: ประวัติงาน & เครื่องมือด่วน ====================
$null = Add-TabButton $tab4 "ดูประวัติงานทั้งหมด (CSV)" 18 18 220 40 $C_Accent {
    if (-not (Test-Path -LiteralPath $HistoryCsv)) { Write-Log "ยังไม่มีประวัติงานในระบบ"; return }
    $rows = Import-Csv -Path $HistoryCsv -Encoding UTF8
    $sum = 0.0
    Write-Log "==================== ประวัติงานรับซ่อมทั้งหมด ($($rows.Count) รายการ) ===================="
    foreach ($r in $rows) {
        $p = 0.0; [void][double]::TryParse($r.Price, [ref]$p); $sum += $p
        Write-Log "$($r.JobId) | $($r.DateTime) | $($r.Customer) | $($r.Symptom) | $($p.ToString('N2')) บาท"
    }
    Write-Log ("ยอดรวมสะสมทั้งหมด: {0:N2} บาท" -f $sum)
    Write-Log "=========================================================================================="
}

$null = Add-TabButton $tab4 "เปิดโฟลเดอร์เก็บใบงาน" 250 18 210 40 $C_Secondary {
    Start-Process explorer.exe -ArgumentList "`"$DataDir`""
}

$null = Add-TabButton $tab4 "เปิด Device Manager" 472 18 185 40 $C_Secondary {
    Start-Process devmgmt.msc
}

$null = Add-TabButton $tab4 "เปิด Task Manager" 669 18 185 40 $C_Secondary {
    Start-Process taskmgr.exe
}

# ปุ่ม Log & Save
$btnClearLog.Add_Click({ $log.Clear() })
$btnSaveLog.Add_Click({
    if ([string]::IsNullOrWhiteSpace($log.Text)) { Say "ยังไม่มีข้อความใน Log"; return }
    $sfd = New-Object Windows.Forms.SaveFileDialog -Property @{
        Filter = "Text Files (*.txt)|*.txt"
        FileName = "ServiceLog_$($env:COMPUTERNAME)_$(Get-Date -Format 'yyyyMMdd_HHmm').txt"
    }
    if ($sfd.ShowDialog() -eq "OK") {
        $log.Text | Out-File -FilePath $sfd.FileName -Encoding UTF8
        Say "บันทึกรายงานแล้วที่:`n$($sfd.FileName)"
    }
})

Write-Log "พร้อมใช้งานระบบศูนย์บริการ ($ShopBrand) — เลือก Tab ด้านบนเพื่อเริ่มทำงาน"
[void]$form.ShowDialog()
