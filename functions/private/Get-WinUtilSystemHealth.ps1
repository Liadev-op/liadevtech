function Get-WinUtilSystemHealth {
    <#
    .SYNOPSIS
        Lee el estado del equipo para la pantalla de Inicio. Solo lectura.
    .OUTPUTS
        Objeto con Cards (datos) y Findings (problemas con su accion sugerida).
    #>

    $cards = New-Object System.Collections.Generic.List[object]
    $findings = New-Object System.Collections.Generic.List[object]

    function Add-Card($Title, $Value) {
        $cards.Add([pscustomobject]@{ Title = $Title; Value = $Value })
    }
    function Add-Finding($Text, $Action, $Button) {
        $findings.Add([pscustomobject]@{ Text = $Text; Action = $Action; Button = $Button })
    }

    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    if ($os) {
        Add-Card "Sistema" "$($os.Caption -replace '^Microsoft ', '') ($($os.BuildNumber))"
        $days = [int][math]::Floor(((Get-Date) - $os.LastBootUpTime).TotalDays)
        Add-Card "Sin reiniciar" $(if ($days -eq 1) { "1 dia" } else { "$days dias" })
        if ($days -ge 7) { Add-Finding "El equipo lleva $days dias sin reiniciar." "" "" }

        $freeGb = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
        $totalGb = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
        Add-Card "Memoria libre" "$freeGb de $totalGb GB"
    }

    $drive = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'" -ErrorAction SilentlyContinue
    if ($drive -and $drive.Size) {
        $percent = [int][math]::Round(100 * $drive.FreeSpace / $drive.Size)
        Add-Card "Disco $env:SystemDrive" "$percent % libre ($([math]::Round($drive.FreeSpace / 1GB)) GB)"
        if ($percent -lt 15) { Add-Finding "Queda poco espacio en $env:SystemDrive." "Ver ajustes" "WPFTab2BT" }
    }

    $unhealthy = @(Get-PhysicalDisk -ErrorAction SilentlyContinue | Where-Object { $_.HealthStatus -ne "Healthy" })
    foreach ($disk in $unhealthy) {
        Add-Finding "El disco '$($disk.FriendlyName)' informa estado $($disk.HealthStatus). Hacer backup." "Ver reparaciones" "WPFTab3BT"
    }

    $license = Get-CimInstance SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($license) {
        $active = $license.LicenseStatus -eq 1
        Add-Card "Activacion" $(if ($active) { "Activado" } else { "Sin activar" })
        if (-not $active) { Add-Finding "Windows no esta activado." "Ver activacion" "WPFTab3BT" }
    }

    $rebootPending = (Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired") -or
        (Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending")
    if ($rebootPending) { Add-Finding "Hay un reinicio pendiente por actualizaciones." "" "" }

    $lastPatch = Get-CimInstance Win32_QuickFixEngineering -ErrorAction SilentlyContinue |
        Where-Object { $_.InstalledOn } | Sort-Object InstalledOn -Descending | Select-Object -First 1
    if ($lastPatch) {
        $patchDays = [int][math]::Floor(((Get-Date) - $lastPatch.InstalledOn).TotalDays)
        Add-Card "Ultimo parche" $lastPatch.InstalledOn.ToString("dd/MM/yyyy")
        if ($patchDays -gt 45) { Add-Finding "No se instalan actualizaciones hace $patchDays dias." "Ver updates" "WPFTab6BT" }
    }

    return [pscustomobject]@{ Cards = $cards.ToArray(); Findings = $findings.ToArray() }
}
