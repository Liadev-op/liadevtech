function Invoke-WPFRepair {
    <#
    .SYNOPSIS
        Ejecuta en segundo plano una reparacion o diagnostico definido en feature.json.
    .DESCRIPTION
        Cada elemento de InvokeScript es un paso. Los reportes y respaldos se guardan en
        la carpeta "reportes" de Liadev Tech, disponible en los pasos como $dir.
    #>
    param([Parameter(Mandatory)][string]$Name)

    $entry = $sync.configs.feature.$Name
    if ($sync.ProcessRunning) {
        Show-WinUtilMessage -Message "Ya hay un proceso en ejecucion." -Title "Liadev Tech" -Icon "Warning"
        return
    }
    if ($entry.confirm) {
        $answer = Show-WinUtilMessage -Message $entry.confirm -Title "Liadev Tech - Confirmar" -Button "YesNo" -Icon "Warning"
        if ($answer -ne "Yes") { return }
    }
    $sync.ProcessRunning = $true
    $sync.StatusBarText.Text = "Ejecutando: $($entry.Content)..."

    Invoke-WPFRunspace -ParameterList @(,("Name", $Name)) -ScriptBlock {
        param($Name)
        $entry = $sync.configs.feature.$Name
        $failed = $false
        try {
            $ErrorActionPreference = "Stop"
            $dir = Join-Path $sync.winutildir "reportes"
            New-Item -Path $dir -ItemType Directory -Force | Out-Null
            Write-WinUtilLog -Component "Repair" -Message "Inicio: $Name"
            Invoke-WPFUIThread -ScriptBlock { Set-WinUtilTaskbaritem -state "Indeterminate" -overlay "logo" }

            foreach ($step in $entry.InvokeScript) {
                $global:LASTEXITCODE = 0
                Write-WinUtilLog -Component "Repair" -Message "Paso: $step"
                & ([scriptblock]::Create($step)) | Out-Host
                if ($global:LASTEXITCODE -ne 0) {
                    $failed = $true
                    Write-WinUtilLog -Level "WARN" -Component "Repair" -Message "Codigo de salida $($global:LASTEXITCODE): $step"
                }
            }
            if ($entry.reboot) { Write-Host "Reinicia el equipo para completar los cambios." -ForegroundColor Yellow }
        } catch {
            $failed = $true
            Write-WinUtilLog -Level "ERROR" -Component "Repair" -Message "$Name`: $($_.Exception.Message)"
        } finally {
            $sync.ProcessRunning = $false
            $sync.repairFailed = $failed
            $sync.repairStatus = if ($failed) {
                "$($entry.Content): termino con errores, revisar la consola"
            } elseif ($entry.reboot) {
                "$($entry.Content): listo, falta reiniciar"
            } else {
                "$($entry.Content): listo"
            }
            Invoke-WPFUIThread -ScriptBlock {
                Set-WinUtilTaskbaritem -state "None" -overlay $(if ($sync.repairFailed) { "warning" } else { "checkmark" })
                $sync.StatusBarText.Text = $sync.repairStatus
            }
            Write-WinUtilLog -Component "Repair" -Message "Fin: $Name (errores: $failed)"
        }
    } | Out-Null
}
