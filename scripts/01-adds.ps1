# ==============================================================================
# SCRIPT 1 : Installation AD DS & Création du Domaine coaxis.local
# ==============================================================================

# 1. Installation de la fonctionnalité Active Directory
Write-Host "Installation des rôles AD DS et Outils d'administration..." -ForegroundColor Green
Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools

# 2. Configuration du mot de passe de restauration (SafeModePassword)
$SafePassword = ConvertTo-SecureString "Azerty1*" -AsPlainText -Force

# 3. Promotion du serveur en contrôleur de domaine (Création de la forêt)
Write-Host "Création du domaine coaxis.local en cours..." -ForegroundColor Green
Install-ADDSForest `
    -DomainName "coaxis.local" `
    -DomainNetbiosName "COAXIS" `
    -SafeModeAdministratorPassword $SafePassword `
    -InstallDns:$true `
    -Force:$true