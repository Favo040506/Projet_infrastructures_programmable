# Projet Infrastructures programmables (HEH, Bloc 3)

Déploiement d'une infrastructure AWS avec Terraform, puis automatisation avec GitHub Actions.

> **État au 15/12/2026** : fiches 1 et 2 terminées, fiche 3 (CI) réalisée sur la branche `feature/ci`. Présentation prévue le 08/01/2027..

## 1. Objectif

Créer, pour trois environnements (`dev`, `staging`, `prod`), une infrastructure AWS à partir d'un **seul code Terraform**. Seules les valeurs des variables changent d'un environnement à l'autre.

- Région : `us-east-1`
- Zones de disponibilité : `us-east-1a` et `us-east-1b`
- Nommage : préfixe `heh-<env>` pour toutes les ressources
- Workflow Git : GitHub Flow (branche `feature/...`, Pull Request, fusion dans `main`)

## 2. Architecture

Pour chaque environnement :

| Composant | Détail |
|---|---|
| VPC | CIDR propre à l'environnement |
| Sous-réseaux publics | 2 (un par zone), /24 |
| Sous-réseaux privés | 2 (un par zone), /24 |
| Internet Gateway | Une, rattachée au VPC |
| NAT Gateway | Une seule (`dev`, `staging`) ou une par zone (`prod`) |
| Security group | HTTP 80 entrant uniquement, pas de SSH, tout le trafic sortant autorisé |
| EC2 | Nginx, page affichant « `<projet> - <environnement>` » |

Principe de fonctionnement :

- Les sous-réseaux **publics** ont une route `0.0.0.0/0` vers l'Internet Gateway.
- Les NAT Gateways sont placées dans les sous-réseaux **publics** et disposent d'une IP élastique.
- Les sous-réseaux **privés** ont une route `0.0.0.0/0` vers la NAT Gateway : leurs instances peuvent sortir vers Internet, mais ne sont pas joignables depuis l'extérieur.

> [À compléter : schéma de l'architecture]

## 3. Paramètres par environnement

| Paramètre | dev | staging | prod |
|---|---|---|---|
| `vpc_cidr` | 10.10.0.0/16 | 10.20.0.0/16 | 10.30.0.0/16 |
| `single_nat_gateway` | true | true | false |
| `instance_type` | t3.micro | t3.small | t3.medium |

Sous-réseaux de `dev` :

| Type | Zone a | Zone b |
|---|---|---|
| Publics | 10.10.101.0/24 | 10.10.102.0/24 |
| Privés | 10.10.1.0/24 | 10.10.2.0/24 |

## 4. Structure du dépôt

```
.
├── scripts/
│   └── create_bucket.sh          # création des buckets d'état (amorçage)
├── terraform/
│   ├── modules/
│   │   ├── network/              # VPC, sous-réseaux, IGW, EIP, NAT, routes
│   │   └── application/          # security group, EC2, Nginx (templates/user_data.sh.tpl)
│   └── environments/
│       └── dev/
│           ├── network/          # appelle le module network
│           └── application/      # appelle le module application
├── docs/
│   └── journal_ia.md             # journal d'usage de l'IA
└── README.md
├── .github/
│   └── workflows/
│       └── ci.yml                # workflow CI (Pull Requests)
```

Chaque environnement est séparé en deux **composants** (`network`, `application`), chacun avec son propre fichier d'état. `application` lit les sorties de `network` avec `terraform_remote_state`.

## 5. State distant

L'état Terraform est stocké dans S3, chiffré, avec un bucket par environnement :

| Environnement | Bucket |
|---|---|
| dev | `heh-tfstate-dev-flavio-heh` |
| staging | `heh-tfstate-staging-flavio-heh` |
| prod | `heh-tfstate-prod-flavio-heh` |

- Un fichier d'état par composant : `network/terraform.tfstate`, `application/terraform.tfstate`.
- Options du backend : `encrypt = true` et `use_lockfile = true` (verrouillage de l'état dans S3).
- Les buckets sont créés par `scripts/create_bucket.sh` (versioning, chiffrement AES256, blocage de l'accès public). C'est la seule ressource non créée par Terraform, car le backend doit exister avant le premier `terraform init`.
- Le suffixe `-flavio-heh` est nécessaire parce que les noms de buckets S3 sont uniques au monde et que `heh-tfstate-dev` était déjà pris.

## 6. Prérequis

- Terraform v1.17.3
- Provider AWS `~> 6.0` (version installée : 6.75.0, figée dans `.terraform.lock.hcl`)
- AWS CLI configurée avec les identifiants temporaires du Learner Lab
- Windows avec PowerShell ou Git Bash

## 7. Déploiement de l'environnement `dev`

### Étape 0 : buckets d'état (une seule fois)

```bash
bash scripts/create_bucket.sh
```

### Étape 1 : réseau

```powershell
cd terraform/environments/dev/network
terraform init
terraform plan
terraform apply
terraform output
```

Résultat obtenu : 15 ressources créées, second `plan` sans changement, une seule NAT Gateway située dans un sous-réseau public, fichier d'état présent dans S3.

### Étape 2 : application

```powershell
cd terraform/environments/dev/application
terraform init
terraform validate
terraform plan
terraform apply
terraform output
```

Le composant `application` lit le VPC et les sous-réseaux publics de `network` via `terraform_remote_state` (le réseau doit donc être déployé avant).

Résultat obtenu : 4 ressources créées (security group, règle entrante HTTP 80, règle sortante, instance EC2). La page `http://<IP publique>` affiche « Infrastructures programmables - dev ».

![alt text](image.png)

### Destruction (à faire à chaque fin de séance)

```powershell
# d'abord application, puis network
cd terraform/environments/dev/application
terraform destroy
cd ../network
terraform destroy
```


## 8. Choix techniques

- **Un seul code, trois environnements** : les différences passent uniquement par les variables (`terraform.tfvars`).
- **Une NAT en `dev` et `staging`** : réduit le coût. Si la zone de la NAT tombe, les sous-réseaux privés perdent l'accès sortant.
- **Une NAT par zone en `prod`** : haute disponibilité, au prix d'un coût plus élevé.
- **Pas de SSH** : le security group n'ouvre que le port 80, ce qui réduit la surface d'attaque.
- **`.terraform.lock.hcl` versionné** : tout le monde (et le pipeline CI) utilise les mêmes versions de providers.
- **`.tfvars` versionnés** : ils ne contiennent que des valeurs de configuration (CIDR, type d'instance), jamais de secrets. L'exclusion par défaut du `.gitignore` a donc été retirée.
- **`*.tpl text eol=lf`** dans `.gitattributes` : évite que le script `user_data` soit enregistré avec des fins de ligne Windows (CRLF), qui feraient échouer l'exécution sur Linux.
- **EC2 durcie** : IMDSv2 obligatoire (`http_tokens = "required"`), disque racine chiffré, aucun accès SSH. L'instance est dans un sous-réseau public avec IP publique uniquement pour pouvoir tester la page en HTTP.
- **Corrections issues de Checkov** : sous-réseaux publics sans IP publique automatique (`map_public_ip_on_launch = false`, l'EC2 demande elle-même son IP), security group par défaut du VPC vidé de ses règles (`aws_default_security_group`), description sur chaque règle du security group, `ebs_optimized = true` sur l'EC2.

## 9. Coûts

Budget du Learner Lab : 50 $ au total.

- NAT Gateway : 0,045 $/h, plus 0,005 $/h pour son IP publique, soit environ 1,20 $ par 24 h.
- La facturation continue **après la fin de la session du lab**.
- Règle : détruire l'infrastructure après chaque séance de travail.
- Ne pas utiliser le bouton **Reset** du lab : l'état Terraform et les ressources deviendraient incohérents.

## 10. Documentation et suivi

- Journal d'usage de l'IA : [`docs/journal_ia.md`](docs/journal_ia.md)

## 11. Intégration continue (GitHub Actions)

Le workflow [`.github/workflows/ci.yml`](.github/workflows/ci.yml) contrôle la qualité, la sécurité et le coût du code Terraform à chaque Pull Request vers `main`. Il ne déploie rien (le déploiement est l'objet de la fiche 4). Les chemins des composants sont écrits dans le workflow, qui est donc « statique » et ne cible que `dev` pour l'instant.

### Authentification et secrets

L'authentification OIDC n'est pas possible avec AWS Academy : le workflow utilise les identifiants temporaires du Learner Lab, stockés dans les secrets GitHub du dépôt.

| Secret | Rôle |
|---|---|
| `AWS_ACCESS_KEY_ID` | Identifiant du Learner Lab |
| `AWS_SECRET_ACCESS_KEY` | Clé secrète du Learner Lab |
| `AWS_SESSION_TOKEN` | Jeton de session du Learner Lab |
| `INFRACOST_API_KEY` | Clé d'API Infracost |

- Ces valeurs ne sont jamais écrites dans le code, le workflow ou un `.tfvars`.
- Les identifiants AWS expirent à la fin de chaque session : avant chaque exécution, faire Start Lab (pas Reset), puis remettre à jour les 3 secrets AWS. Sinon, `init` et `plan` échouent avec une erreur 403.
- Après la mise à jour des secrets, les jobs se relancent avec Actions, Re-run all jobs, sans nouveau commit.

### Fonctionnement

Le workflow se déclenche à l'ouverture ou à la mise à jour d'une Pull Request vers `main`. Ses permissions se limitent à `contents: read` et `pull-requests: write`. Un job par composant (`network`, `application`) est lancé avec une matrice, sans `fail-fast`, pour obtenir le résultat des deux.

| Ordre | Étape | Rôle |
|---|---|---|
| 1 | Checkout | Récupère le code |
| 2 | Configure AWS credentials | Charge les secrets AWS |
| 3 | Setup Terraform | Installe la version 1.17.3 |
| 4 | `terraform fmt -check` | Vérifie le formatage de tout le dossier `terraform/` |
| 5 | `terraform init` | Initialise le backend S3 et les providers |
| 6 | `terraform validate` | Vérifie la syntaxe et la cohérence |
| 7 | `terraform plan` | Calcule les changements, sans rien appliquer |
| 8 | Checkov | Analyse statique de sécurité |
| 9 | Infracost | Estime le coût mensuel |
| 10 | Commentaire de PR | Publie les résultats avec `actions/github-script` |
| 11 | Vérification finale | Fait échouer le job si une étape de contrôle a échoué |

Chaque étape de contrôle a un `id` et `continue-on-error: true`, ce qui permet au commentaire de lire son résultat et de s'exécuter même après un échec. La vérification finale rend ensuite le job rouge si `fmt`, `init`, `validate`, `plan` ou Checkov a échoué. Infracost n'en fait pas partie : c'est une information, pas un contrôle.

### Commentaire de Pull Request

Un commentaire par composant, mis à jour à chaque push grâce à un marqueur HTML invisible. Il contient le titre (chemin du composant), le statut de chaque étape, les règles Checkov en échec, le plan et l'estimation des coûts dans des sections repliables. Les nombres de 12 chiffres (numéros de compte AWS) sont remplacés par `XXXX` avant publication.

### Job de synthèse `CI global`

Le job `CI global` (`re-actors/alls-green`) dépend de tous les autres jobs et s'exécute toujours (`always()`) : sans cela, un job précédent en échec le ferait ignorer, et GitHub le considérerait comme réussi pour la protection de branche. C'est le seul statut à exiger dans la protection de `main` (fiche 4).

### Exceptions Checkov

| Contrôle | Ressource | Justification |
|---|---|---|
| CKV2_AWS_11 | VPC (`modules/network`) | Pas de logs de flux en dev : coût et création de rôles IAM restreinte dans le Learner Lab |
| CKV_AWS_260 | Règle HTTP (`modules/application`) | Port 80 ouvert à Internet : exigence du projet (Nginx public, pas de SSH) |
| CKV_AWS_88 | EC2 | Instance joignable depuis Internet : exigence du projet |
| CKV_AWS_126 | EC2 | Monitoring détaillé payant, budget limité à 50 $ |
| CKV2_AWS_41 | EC2 | Nginx n'appelle aucun service AWS, aucun rôle IAM nécessaire |

Les exceptions sont écrites dans le code (commentaires `#checkov:skip=...` avec la raison).

### Estimation des coûts (Infracost)

Estimations mensuelles pour une infrastructure allumée 730 h (l'usage de données n'est pas estimé) :

| Composant | Coût mensuel | Détail |
|---|---|---|
| `network` | 32,85 $ | NAT Gateway en continu |
| `application` | 8,39 $ | EC2 t3.micro (7,59 $) et disque gp2 de 8 Go (0,80 $) |

L'application GitHub d'Infracost n'est pas utilisée : l'estimation vient uniquement de l'étape Infracost du workflow.

### Tests en situation d'échec

- Description supprimée sur une règle du security group : Checkov en échec sur `application`, commentaire mis à jour avec la règle, `application` et `CI global` rouges, `network` vert.
- Mauvais formatage dans un module : `fmt` en échec, les autres étapes poursuivies, commentaire publié, `CI global` rouge.

Dans les deux cas, le retour arrière par `git revert` a ramené les trois checks au vert.


