# Documentation Lab Active Directory - Domain `coaxis.local`

Ce document récapitule la configuration complète du lab Active Directory mis en place sur VMware. Il sert de guide pour reconstruire le lab à zéro ou pour le faire évoluer.

---

## 1. Informations Générales du Lab

* **Hyperviseur** : VMware Workstation / ESXi
* **Nom de Domaine Active Directory** : `coaxis.local`
* **NetBIOS Name** : `COAXIS`
* **Mot de passe par défaut (Lab)** : `Azerty1*`
* **Serveur Contrôleur de Domaine (DC)** :
  * **Nom de la VM** : `SRV-AD01`
  * **OS** : Windows Server 2022 Datacenter / Standard
  * **Adresse IP** : Statique (ex. `192.168.1.10/24`)
  * **DNS Principal** : `127.0.0.1` (ou IP locale du serveur)

---

## 2. Structure des Unités d'Organisation (OUs)

La structure de l'annuaire est centralisée sous l'OU principale `coaxis` pour faciliter l'administration et le déploiement des GPO :

```text
DC=coaxis,DC=local
└── OU=coaxis
    ├── OU=DIRECTION     (Contient les 2 utilisateurs de la direction)
    ├── OU=UTILISATEURS  (Contient les 18 utilisateurs standards)
    └── OU=ORDINATEURS   (Destinée aux postes de travail Windows 10/11)
```

---

## 3. Répartition des Utilisateurs (20 Comptes)

Les 20 comptes utilisateurs ont été créés avec les propriétés suivantes :
* **Mot de passe initial** : `Azerty1*`
* **Expiration mot de passe** : Désactivée pour le lab (`-ChangePasswordAtLogon $false`)
* **Comptes activés** : Oui

| OU | Nombre de comptes | Exemples de rôles / Titres |
| :--- | :--- | :--- |
| **DIRECTION** | 2 | Directeur Général, Directrice Financière |
| **UTILISATEURS** | 18 | Chefs de projet, Développeurs, Techniciens, RH, Comptables, Commercial |

*Le détail complet des identifiants (UPN, SamAccountName, Emails) se trouve dans le fichier `utilisateurs_coaxis.xlsx`.*

---

## 4. Procédure de Déploiement (Rejouer le Lab)

### Étape 1 : Préparation du Serveur
1. Installer Windows Server 2022 sur VMware.
2. Renommer la machine en `SRV-AD01`.
3. Configurer l'IP fixe et le serveur DNS local.

### Étape 2 : Installation AD DS et Création du Domaine
Exécuter dans PowerShell Administrateur :
```powershell
Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools

$SafePassword = ConvertTo-SecureString "Azerty1*" -AsPlainText -Force
Install-ADDSForest `
    -DomainName "coaxis.local" `
    -NetbiosName "COAXIS" `
    -SafeModeAdministratorPassword $SafePassword `
    -InstallDns:$true `
    -Force:$true
```
*(Le serveur redémarrera automatiquement).*

### Étape 3 : Création de la Structure d'OUs
Après redémarrage, ouvrir PowerShell Administrateur :
```powershell
$DomainDN = "DC=coaxis,DC=local"
New-ADOrganizationalUnit -Name "coaxis" -Path $DomainDN -ProtectedFromAccidentalDeletion $true

$SubOUs = @("DIRECTION", "UTILISATEURS", "ORDINATEURS")
$ParentOU = "OU=coaxis,$DomainDN"

foreach ($OU in $SubOUs) {
    New-ADOrganizationalUnit -Name $OU -Path $ParentOU -ProtectedFromAccidentalDeletion $true
}
```

### Étape 4 : Importation Automatique des Utilisateurs
1. Placer `utilisateurs_coaxis.xlsx` dans `C:\Lab\`.
2. Exécuter le script d'importation PowerShell avec le module `ImportExcel`.

---

## 5. Axes d'Évolution et Prochaines Étapes

Pour faire évoluer ce lab, voici les étapes recommandées :

1. **Gestion des Groupes de Sécurité** :
   * Créer des groupes global/universels (`GRP_DIRECTION`, `GRP_COMPTABILITE`, `GRP_IT`) pour gérer les autorisations par rôle plutôt que par utilisateur.
2. **Stratégies de Groupe (GPO)** :
   * Déployer une GPO de sécurité sur l'OU `DIRECTION` (verrouillage de session plus rapide, complexité renforcée).
   * Configurer le mappage de lecteurs réseau et l'installation d'imprimantes via GPO sur l'OU `UTILISATEURS`.
3. **Services de Infrastructure** :
   * Installer et configurer le rôle **DHCP** sur Server 2022 avec autorisation dans Active Directory.
   * Configurer un partage de fichiers (File Server) avec gestion des droits NTFS et droits de partage via les groupes AD.
4. **Jonction de Machines Clients** :
   * Ajouter une VM Windows 10/11 au domaine `coaxis.local` et la déplacer dans l'OU `OU=ORDINATEURS,OU=coaxis,DC=coaxis,DC=local`.
```
eof

Ce README vous permettra de retrouver l'ensemble de votre architecture et de suivre la progression de vos manipulations.

<ElicitationsGroup message="Souhaitez-vous poursuivre la configuration de votre lab Active Directory ?">
  <Elicitation label="Script pour jonction client" query="Peux-tu me donner le script PowerShell pour joindre une machine cliente Windows 10/11 au domaine coaxis.local et la placer dans l'OU ORDINATEURS ?"/>
  <Elicitation label="Configurer les GPO de base" query="Peux-tu me proposer les Stratégies de Groupe (GPO) essentielles à mettre en place pour les OUs DIRECTION et UTILISATEURS ?"/>
</ElicitationsGroup>