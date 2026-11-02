# ==============================================================================
# SCRIPT 2 : Création des Unités d'Organisation (OUs)
# ==============================================================================

$DomainDN = "DC=coaxis,DC=local"

# 1. Création de l'OU Principale "coaxis"
Write-Host "Création de l'OU racine 'coaxis'..." -ForegroundColor Green
New-ADOrganizationalUnit -Name "coaxis" -Path $DomainDN -ProtectedFromAccidentalDeletion $true

# 2. Création des sous-OUs dans "coaxis"
$SubOUs = @("DIRECTION", "UTILISATEURS", "ORDINATEURS")
$ParentOU = "OU=coaxis,$DomainDN"

foreach ($OU in $SubOUs) {
    Write-Host "Création de la sous-OU '$OU'..." -ForegroundColor Green
    New-ADOrganizationalUnit -Name $OU -Path $ParentOU -ProtectedFromAccidentalDeletion $true
}

Write-Host "Structure des OUs créée avec succès !" -ForegroundColor Cyan