# Documentation Lab Active Directory - Domaine `coaxis.local`

Ce document récapitule la configuration complète du lab Active Directory mis en place sur VMware. Il sert de guide pour reconstruire le lab à zéro, le maintenir ou le faire évoluer.

## 1. Informations Générales du Lab

* **Hyperviseur** : VMware Workstation / ESXi

* **Nom de Domaine Active Directory** : `coaxis.local`

* **NetBIOS Name** : `COAXIS`

* **Mot de passe par défaut (Lab)** : `Azerty1*`

* **Sous-réseau du Lab** : `192.168.30.0/24`

### Inventaire des Équipements

| Nom de la VM | Rôle / Usage | OS | Adresse IP | Masque / GW | DNS Principal | 
| ----- | ----- | ----- | ----- | ----- | ----- | 
| **`SRV-AD01`** | Contrôleur de Domaine (DC) | Windows Server 2022 | `192.168.30.10` | `/24` | `127.0.0.1` | 
| **`PC-ADMIN01`** | Administration distante | Windows 11 Pro | `192.168.30.20` | `/24` | `192.168.30.10` | 

## 2. Structure des Unités d'Organisation (OUs)

La structure de l'annuaire est centralisée sous l'OU principale `coaxis` pour faciliter l'administration et le déploiement des GPO :

```
DC=coaxis,DC=local
└── OU=coaxis
    ├── OU=ADMINISTRATION (Comptes Administrateurs & Groupe d'accès)
    ├── OU=DIRECTION      (Contient les 2 utilisateurs de la direction)
    ├── OU=UTILISATEURS   (Contient les 18 utilisateurs standards)
    └── OU=ORDINATEURS    (Destinée aux postes de travail et au PC admin)

```

## 3. Répartition des Utilisateurs et Groupes

Les comptes utilisateurs ont été initialement créés avec les propriétés suivantes :

* **Mot de passe initial** : `Azerty1*`

* **Expiration mot de passe** : Désactivée pour le lab (`-ChangePasswordAtLogon $false`)

* **Comptes activés** : Oui

| OU | Description / Contenu | 
| ----- | ----- | 
| **ADMINISTRATION** | Contient les comptes administrateurs et le groupe `GRP_Acces_PC_Admin`. | 
| **DIRECTION** | 2 utilisateurs (Directeur Général, Directrice Financière). | 
| **UTILISATEURS** | 18 utilisateurs standards (Chefs de projet, Développeurs, Techniciens, RH, Comptables, Commercial). | 

*Le détail complet des identifiants (UPN, SamAccountName, Emails) se trouve dans le fichier `utilisateurs_coaxis.xlsx`.*

## 4. Procédure de Déploiement (Rejouer le Lab)

### Étape 1 : Préparation du Serveur AD (`SRV-AD01`)

1. Installer Windows Server 2022 sur VMware.

2. Renommer la machine en `SRV-AD01`.

3. Configurer l'IP fixe : `192.168.30.10/24` (DNS : `127.0.0.1`).

### Étape 2 : Installation AD DS et Création du Domaine

Exécuter dans PowerShell Administrateur sur `SRV-AD01` :

```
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

### Étape 3 : Création de la Structure d'OUs et Groupes

Après redémarrage, ouvrir PowerShell Administrateur sur `SRV-AD01` :

```
$DomainDN = "DC=coaxis,DC=local"
New-ADOrganizationalUnit -Name "coaxis" -Path $DomainDN -ProtectedFromAccidentalDeletion $true

$SubOUs = @("ADMINISTRATION", "DIRECTION", "UTILISATEURS", "ORDINATEURS")
$ParentOU = "OU=coaxis,$DomainDN"

foreach ($OU in $SubOUs) {
    New-ADOrganizationalUnit -Name $OU -Path $ParentOU -ProtectedFromAccidentalDeletion $true
}

# Création du groupe de sécurité dédié à l'accès au PC Admin
New-ADGroup -Name "GRP_Acces_PC_Admin" `
    -GroupScope Global `
    -GroupCategory Security `
    -Path "OU=ADMINISTRATION,$ParentOU" `
    -Description "Groupe autorisant l'accès local et RDP au poste PC-ADMIN01"

```

### Étape 4 : Importation Automatique des Utilisateurs

1. Placer `utilisateurs_coaxis.xlsx` dans `C:\Lab\`.

2. Exécuter le script d'importation PowerShell avec le module `ImportExcel`.

## 5. Stratégies de Groupe (GPO) Déployées

### 5.1. Restriction d'Accès au Poste Admin (`Securite-Restriction-Acces-PC-Admin`)

* **Cible** : `OU=ORDINATEURS,OU=coaxis,DC=coaxis,DC=local` (ou lié au poste `PC-ADMIN01`)

* **Description** : Restreint l'ouverture de session locale et RDP aux seuls membres de `COAXIS\GRP_Acces_PC_Admin` et à l'administrateur du domaine.

* **Emplacement Paramètre** : `Configuration ordinateur > Paramètres Windows > Paramètres de sécurité > Stratégies locales > Attribution des droits utilisateur`

  * *Autoriser l'ouverture de session locale*

  * *Autoriser l'ouverture de session via les services Bureau à distance*

### 5.2. GPO Sécurité Renforcée Direction (`GPO_Securite_DIRECTION`)

* **Cible** : `OU=DIRECTION,OU=coaxis,DC=coaxis,DC=local`

* **Description** : Applique un niveau de protection supérieur pour les comptes sensibles de la Direction Général / Financière.

#### Paramètres Configurés :

1. **Verrouillage automatique de session (Écran de veille de sécurité)** :

   * `Configuration utilisateur > Stratégies > Modèles d'administration > Panneau de configuration > Personnalisation`

     * *Activer l'écran de veille* : **Activé**

     * *Protéger par mot de passe à la reprise* : **Activé**

     * *Délai d'expiration de l'écran de veille* : **300 secondes (5 minutes)**

2. **Restriction des périphériques de stockage amovibles (Clés USB)** :

   * `Configuration utilisateur > Stratégies > Modèles d'administration > Système > Accès au stockage amovible`

     * *Disques amovibles : Refuser l'accès en lecture* : **Activé**

     * *Disques amovibles : Refuser l'accès en écriture* : **Activé**

3. **Politique de mot de passe affinée (Fine-Grained Password Policy - FGPP)** *(Optionnel via ADSI)* :

   * Expiration des mots de passe fixée à 60 jours pour l'OU Direction.

   * Longueur minimale du mot de passe : 14 caractères.

## 6. Configuration du Poste Administrateur (`PC-ADMIN01`)

### 6.1. Jonction au Domaine et Sécurisation d'Accès

1. Installer Windows 11 Pro sur VMware et nommer la machine `PC-ADMIN01`.

2. Configurer la carte réseau :

   * **Adresse IP** : `192.168.30.20/24`

   * **DNS préféré** : `192.168.30.10`

3. Joindre le domaine et placer la VM dans l'OU `ORDINATEURS` via PowerShell :

   ```
   Add-Computer -DomainName "coaxis.local" -OUPath "OU=ORDINATEURS,OU=coaxis,DC=coaxis,DC=local" -Restart
   
   ```

### 6.2. Déploiement des Outils d'Administration

1. **Outils RSAT (Remote Server Administration Tools)** :
   Exécuter dans PowerShell Administrateur sur `PC-ADMIN01` :

   ```
   # Installation des consoles Active Directory, DNS et DHCP
   Get-WindowsCapability -Online -Name RSAT.ActiveDirectory* | Add-WindowsCapability -Online
   Get-WindowsCapability -Online -Name RSAT.Dns* | Add-WindowsCapability -Online
   Get-WindowsCapability -Online -Name RSAT.DHCP* | Add-WindowsCapability -Online
   
   ```

2. **Prise de main à distance (Windows RDP Client)** :

   * Commande de connexion au serveur : `mstsc /v:192.168.30.10`

3. **Remote PowerShell (CLI à distance)** :

   * Activer WinRM si nécessaire : `Enable-PSRemoting -Force`

   * Session distante vers `SRV-AD01` :

     ```
     Enter-PSSession -ComputerName SRV-AD01 -Credential (Get-Credential)
     
     ```

4. **Suite d'outils Sysinternals** :

   * Répertoire d'installation : `C:\Tools\Sysinternals\`

   * Contient les outils d'analyse système avancés (*Process Explorer*, *Autoruns*, *ProcMon*, *TCPView*).

## 7. Axes d'Évolution et Prochaines Étapes

1. **GPO Utilisateurs Standards** :

   * Configurer le mappage automatique des lecteurs réseau (ex. `H:\` pour dossier personnel, `S:\` pour partage d'entreprise) et l'installation d'imprimantes via GPO sur l'OU `UTILISATEURS`.

2. **Services d'Infrastructure** :

   * Installer et configurer le rôle **DHCP** sur `SRV-AD01` (étendue `192.168.30.100` à `192.168.30.200`).

   * Configurer un serveur de fichiers (File Server) avec partages réseau et droits NTFS par groupe AD.