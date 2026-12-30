function Update-WinUtilHomePanel {
    <#
    .SYNOPSIS
        Revisa el equipo en segundo plano y muestra el resultado en Inicio.
    #>

    $sync.HomeSummary.Text = "Revisando el equipo..."

    Invoke-WPFRunspace -ScriptBlock {
        $sync.systemHealth = Get-WinUtilSystemHealth
        Invoke-WPFUIThread -ScriptBlock { Show-WinUtilHomeHealth }
    } | Out-Null
}

function Show-WinUtilHomeHealth {
    <#
    .SYNOPSIS
        Dibuja las tarjetas y avisos de Inicio a partir de $sync.systemHealth.
    #>

    $health = $sync.systemHealth
    $sync.HomeCardsPanel.Children.Clear()
    $sync.HomeFindingsPanel.Children.Clear()

    function New-HomeText($Text, $Size, $Opacity) {
        $block = New-Object Windows.Controls.TextBlock
        $block.Text = $Text
        $block.FontSize = $Size
        $block.Opacity = $Opacity
        $block.TextWrapping = "Wrap"
        $block.VerticalAlignment = "Center"
        $block.Background = [Windows.Media.Brushes]::Transparent
        $block.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, "MainForegroundColor")
        return $block
    }

    function New-HomeBorder {
        $border = New-Object Windows.Controls.Border
        $border.CornerRadius = 10
        $border.Padding = "14,10"
        $border.Margin = "0,0,8,8"
        $border.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, "CardBackgroundColor")
        return $border
    }

    foreach ($card in $health.Cards) {
        $border = New-HomeBorder
        $border.MinWidth = 190
        $stack = New-Object Windows.Controls.StackPanel
        $stack.Children.Add((New-HomeText $card.Title 12 0.7)) | Out-Null
        $stack.Children.Add((New-HomeText $card.Value 17 1)) | Out-Null
        $border.Child = $stack
        $sync.HomeCardsPanel.Children.Add($border) | Out-Null
    }

    foreach ($finding in $health.Findings) {
        $border = New-HomeBorder
        $row = New-Object Windows.Controls.DockPanel

        if ($finding.Button) {
            $button = New-Object Windows.Controls.Button
            $button.Content = $finding.Action
            $button.Width = [double]::NaN
            $button.Tag = $finding.Button
            $button.Add_Click({ Invoke-WPFButton $this.Tag })
            [Windows.Controls.DockPanel]::SetDock($button, "Right")
            $row.Children.Add($button) | Out-Null
        }

        $row.Children.Add((New-HomeText $finding.Text 13 1)) | Out-Null
        $border.Child = $row
        $sync.HomeFindingsPanel.Children.Add($border) | Out-Null
    }

    $count = @($health.Findings).Count
    $sync.HomeSummary.Text = switch ($count) {
        0 { "No se detectaron problemas en las comprobaciones basicas." }
        1 { "Hay 1 cosa para revisar." }
        default { "Hay $count cosas para revisar." }
    }
}
