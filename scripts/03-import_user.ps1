# ==============================================================================
# SCRIPT 3 : Importation des utilisateurs depuis le fichier Excel
# ==============================================================================

# Installation du module d'interaction Excel ImportExcel si non présent[cite: 2]
if (-not (Get-Module -ListAvailable -Name ImportExcel)) {
    Write-Host "Installation du module PowerShell ImportExcel..." -ForegroundColor Yellow
    Install-Module -Name ImportExcel -Force -Scope CurrentUser
}

$ExcelPath = "C:\scripts\utilisateurs_coaxis.xlsx"
$DomainDN = "DC=coaxis,DC=local"
$Password = ConvertTo-SecureString "Azerty1*" -AsPlainText -Force

# Lecture des données du fichier Excel[cite: 2]
$Users = Import-Excel -Path $ExcelPath

foreach ($User in $Users) {
    $TargetOU = "OU=$($User.OU),OU=coaxis,$DomainDN"
    
    # Vérification si l'utilisateur existe déjà[cite: 2]
    if (-not (Get-ADUser -Filter "SamAccountName -eq '$($User.SamAccountName)'")) {
        Write-Host "Création de l'utilisateur : $($User.DisplayName) dans l'OU $($User.OU)..." -ForegroundColor Green
        
        New-ADUser `
            -Name $User.DisplayName `
            -SamAccountName $User.SamAccountName `
            -GivenName $User.GivenName `
            -Surname $User.Surname `
            -DisplayName $User.DisplayName `
            -UserPrincipalName $User.UserPrincipalName `
            -EmailAddress $User.Email `
            -Title $User.Title `
            -Department $User.Department `
            -Path $TargetOU `
            -AccountPassword $Password `
            -Enabled $true `
            -ChangePasswordAtLogon $false
    } else {
        Write-Host "L'utilisateur $($User.SamAccountName) existe déjà." -ForegroundColor Yellow
    }
}

Write-Host "Importation des 20 utilisateurs terminée avec succès !" -ForegroundColor Cyan