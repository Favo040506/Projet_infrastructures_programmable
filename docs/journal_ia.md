# Journal d'usage de l'IA

| Date et étape | Outil IA et objectif du prompt | Ce que j'ai retenu | Ce que j'ai vérifié, modifié ou rejeté |
|---|---|---|---|
| 14/12/2026, étape 1 | Claude : savoir quoi mettre en place pour la fiche 1 | Les buckets d'état doivent exister avant le premier `terraform init` | Comparé avec la fiche 1 |
| 14/12/2026, étape 1 | Claude : choisir le `.gitignore` | Le template Terraform ignore les `*.tfvars` | Retiré cette exclusion pour versionner les `.tfvars` (sans secrets) |
| 14/12/2026, étape 1 | Claude : configurer l'AWS CLI, erreur `Unable to parse config file` | Le fichier `credentials` doit avoir un format et un encodage corrects | Cause et correction : [à compléter] |
| 14/12/2026, étape 1 | Claude : script de création des buckets (généré par l'IA) | Versioning, chiffrement AES256, blocage de l'accès public | Exécuté, buckets vérifiés avec `aws s3 ls` et les commandes `get-bucket-*` |
| 14/12/2026, étape 1 | Claude : erreur `BucketAlreadyExists` | Les noms de buckets S3 sont uniques au monde | Ajouté le suffixe `-flavio-heh` |
| 14/12/2026, étape 1 | Claude : envoyer le travail sur GitHub | Branche, commit, push, Pull Request (GitHub Flow) | [à compléter après la fusion] |