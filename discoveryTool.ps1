Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# --- LOAD .ENV VARIABLES ---
$envFile = "$PSScriptRoot\.env"
if (Test-Path $envFile) {
    Get-Content $envFile | Where-Object { $_ -match '=' -and $_ -notmatch '^#' } | ForEach-Object {
        $name, $value = $_ -split '=', 2
        [System.Environment]::SetEnvironmentVariable($name.Trim(), $value.Trim(), "Process")
    }
} else {
    [System.Windows.Forms.MessageBox]::Show("Error: .env file not found at $envFile", "Config Missing")
    return
}

# --- MAP VARIABLES FROM ENV ---
$adminUsername = $env:AD_ADMIN_USER
# We split the domains by comma to turn the string into an array
$Domains = $env:AD_DOMAINS -split "," 

# --- STAGE 0: INITIAL AUTHENTICATION ---
# We use the $adminUsername variable here so it pulls from your .env
$adminCreds = Get-Credential -UserName $adminUsername -Message "Enter Admin Credentials for $adminUsername"

# --- GUI FORM CONFIGURATION ---
$form = New-Object System.Windows.Forms.Form
$form.Text = "AD User Group Discovery Tool"
$form.Size = New-Object System.Drawing.Size(600, 700)
$form.StartPosition = "CenterScreen"

# Search Label
$lblSearch = New-Object System.Windows.Forms.Label
$lblSearch.Text = "Enter User Name, ID, or Email:"
$lblSearch.Location = New-Object System.Drawing.Point(20, 15)
$lblSearch.AutoSize = $true
$form.Controls.Add($lblSearch)

# Search Input Box
$txtSearch = New-Object System.Windows.Forms.TextBox
$txtSearch.Location = New-Object System.Drawing.Point(20, 40)
$txtSearch.Size = New-Object System.Drawing.Size(350, 25)
$form.Controls.Add($txtSearch)

# Search Button
$btnSearch = New-Object System.Windows.Forms.Button
$btnSearch.Text = "Search"
$btnSearch.Location = New-Object System.Drawing.Point(380, 38)
$btnSearch.Size = New-Object System.Drawing.Size(80, 25)
$form.Controls.Add($btnSearch)

# Clear Button
$btnClear = New-Object System.Windows.Forms.Button
$btnClear.Text = "Clear All"
$btnClear.Location = New-Object System.Drawing.Point(470, 38)
$btnClear.Size = New-Object System.Drawing.Size(80, 25)
$form.Controls.Add($btnClear)

# Terminal Style Display Box
$txtDisplay = New-Object System.Windows.Forms.TextBox
$txtDisplay.Multiline = $true
$txtDisplay.Location = New-Object System.Drawing.Point(20, 80)
$txtDisplay.Size = New-Object System.Drawing.Size(540, 560)
$txtDisplay.ReadOnly = $true
$txtDisplay.ScrollBars = "Both"
$txtDisplay.BackColor = [System.Drawing.Color]::Black
$txtDisplay.ForeColor = [System.Drawing.Color]::White
$txtDisplay.Font = New-Object System.Drawing.Font("Consolas", 10)
$form.Controls.Add($txtDisplay)

# --- HELPER FUNCTIONS ---

function Write-Terminal($message) {
    $txtDisplay.AppendText("$message`r`n")
}

function Invoke-Discovery {
    $txtDisplay.Clear()
    $inputUser = $txtSearch.Text.Trim()
    
    if ([string]::IsNullOrWhiteSpace($inputUser)) {
        Write-Terminal "ERROR: Please enter a user identity."
        return
    }

    Write-Terminal "Searching for '$inputUser' across configured domains..."
    
    $foundUser = $null
    $userDomain = $null

    foreach ($dom in $Domains) {
        $dom = $dom.Trim() # Clean up any accidental spaces from the .env
        try {
            $foundUser = Get-ADUser -Filter "EmailAddress -eq '$inputUser' -or mail -eq '$inputUser' -or SamAccountName -eq '$inputUser'" `
                                    -Server $dom -Credential $adminCreds -Properties MemberOf, DisplayName -ErrorAction SilentlyContinue
            if ($foundUser) { 
                $userDomain = $dom
                break 
            }
        } catch {}
    }

    if ($foundUser) {
        Write-Terminal "------------------------------------------------"
        Write-Terminal "USER FOUND"
        Write-Terminal "Name:    $($foundUser.DisplayName)"
        Write-Terminal "ID:      $($foundUser.SamAccountName)"
        Write-Terminal "Domain:  $userDomain"
        Write-Terminal "------------------------------------------------"
        
        if ($foundUser.MemberOf) {
            $allGroups = foreach ($groupDN in $foundUser.MemberOf) {
                ($groupDN -split ",*..=")[1]
            }

            $securityGroups = $allGroups | Where-Object { $_ -match "^S_" } | Sort-Object
            $distributionGroups = $allGroups | Where-Object { $_ -match "^D_" } | Sort-Object
            $otherGroups = $allGroups | Where-Object { $_ -notmatch "^S_" -and $_ -notmatch "^D_" } | Sort-Object

            Write-Terminal "TOTAL GROUPS FOUND: $($allGroups.Count)"
            Write-Terminal "================================================"

            if ($securityGroups) {
                Write-Terminal "`r`n[ SECURITY GROUPS ]"
                foreach ($g in $securityGroups) { Write-Terminal $g }
            }

            if ($distributionGroups) {
                Write-Terminal "`r`n[ DISTRIBUTION GROUPS ]"
                foreach ($g in $distributionGroups) { Write-Terminal $g }
            }

            if ($otherGroups) {
                Write-Terminal "`r`n[ OTHER / GENERAL GROUPS ]"
                foreach ($g in $otherGroups) { Write-Terminal $g }
            }
        } else {
            Write-Terminal "User is not a member of any security groups."
        }
    } else {
        Write-Terminal "!!! [FAILED] User '$inputUser' not found."
    }
}

# --- EVENT HANDLERS ---

$btnSearch.Add_Click({ Invoke-Discovery })

$txtSearch.Add_KeyDown({
    if ($_.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
        Invoke-Discovery
        $_.SuppressKeyPress = $true
    }
})

$btnClear.Add_Click({
    $txtSearch.Clear()
    $txtDisplay.Clear()
})

$form.ShowDialog()
