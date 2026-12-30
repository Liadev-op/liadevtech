function Update-WinUtilQueuePanel {
    <#
    .SYNOPSIS
        Redibuja la cola de cambios pendientes a partir de las selecciones actuales.
    .DESCRIPTION
        La cola se oculta si no hay nada seleccionado. Los interruptores (toggles) no
        aparecen porque se aplican en el momento.
    #>

    if ($null -eq $sync.QueueItemsPanel) { return }

    $groups = @(
        @{ Title = "Programas";       List = "selectedApps";     Buttons = @("WPFInstall") }
        @{ Title = "Ajustes";         List = "selectedTweaks";   Buttons = @("WPFTweaksbutton", "WPFUndoall") }
        @{ Title = "Caracteristicas"; List = "selectedFeatures"; Buttons = @("WPFQueueFeatures") }
        @{ Title = "Quitar apps";     List = "selectedAppx";     Buttons = @("WPFRemoveSelectedAppx") }
    )

    $sync.QueueItemsPanel.Children.Clear()
    $total = 0

    foreach ($group in $groups) {
        $items = @($sync.($group.List))
        $total += $items.Count

        foreach ($buttonName in $group.Buttons) {
            if ($sync[$buttonName]) {
                $sync[$buttonName].Visibility = if ($items.Count -gt 0) { "Visible" } else { "Collapsed" }
            }
        }
        if ($items.Count -eq 0) { continue }

        $header = New-Object Windows.Controls.TextBlock
        $header.Text = "$($group.Title) ($($items.Count))"
        $header.FontWeight = "SemiBold"
        $header.Margin = "0,6,0,4"
        $header.Background = [Windows.Media.Brushes]::Transparent
        $sync.QueueItemsPanel.Children.Add($header) | Out-Null

        foreach ($name in $items) {
            $label = Get-WinUtilQueueLabel -Name $name

            $row = New-Object Windows.Controls.DockPanel
            $row.Margin = "0,0,0,2"

            $remove = New-Object Windows.Controls.Button
            $remove.Content = [string][char]0x00D7
            $remove.Width = 32
            $remove.Height = 22
            $remove.Background = [Windows.Media.Brushes]::Transparent
            $remove.BorderBrush = [Windows.Media.Brushes]::Transparent
            $remove.Tag = @{ Name = $name; List = $group.List }
            $remove.ToolTip = "Sacar de la cola"
            [Windows.Controls.DockPanel]::SetDock($remove, "Right")
            $remove.Add_Click({
                Remove-WinUtilQueueItem -Name $this.Tag.Name -ListName $this.Tag.List
            })

            $text = New-Object Windows.Controls.TextBlock
            $text.Text = $label
            $text.ToolTip = $label
            $text.TextTrimming = "CharacterEllipsis"
            $text.VerticalAlignment = "Center"
            $text.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, "MainForegroundColor")
            $text.Background = [Windows.Media.Brushes]::Transparent

            $row.Children.Add($remove) | Out-Null
            $row.Children.Add($text) | Out-Null
            $sync.QueueItemsPanel.Children.Add($row) | Out-Null
        }
    }

    $sync.QueueTitle.Text = "Cola de cambios ($total)"
    $sync.WPFQueuePanel.Visibility = if ($total -gt 0) { "Visible" } else { "Collapsed" }
}

function Get-WinUtilQueueLabel {
    <#
    .SYNOPSIS
        Devuelve el nombre visible de un elemento seleccionado.
    #>
    param([Parameter(Mandatory)][string]$Name)

    foreach ($config in @($sync.configs.applicationsHashtable, $sync.configs.appxHashtable)) {
        if ($config -and $config[$Name]) {
            return $config[$Name].content
        }
    }
    foreach ($config in @($sync.configs.tweaks, $sync.configs.feature)) {
        if ($config -and $config.$Name) {
            return $config.$Name.Content
        }
    }
    return $Name
}

function Remove-WinUtilQueueItem {
    <#
    .SYNOPSIS
        Saca un elemento de la cola y desmarca su casilla si existe.
    #>
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$ListName
    )

    $checkbox = $sync[$Name]
    if ($checkbox -is [System.Windows.Controls.CheckBox] -and $checkbox.IsChecked) {
        # El evento Unchecked actualiza la lista y redibuja la cola
        $checkbox.IsChecked = $false
    }
    if ($sync.$ListName.Contains($Name)) {
        [void]$sync.$ListName.Remove($Name)
        Update-WinUtilSelectionCounters -ListName $ListName
        Update-WinUtilQueuePanel
    }
}

function Clear-WinUtilQueue {
    <#
    .SYNOPSIS
        Vacia toda la cola de cambios.
    #>
    foreach ($listName in "selectedApps", "selectedTweaks", "selectedFeatures", "selectedAppx") {
        foreach ($name in @($sync.$listName)) {
            Remove-WinUtilQueueItem -Name $name -ListName $listName
        }
    }
}
