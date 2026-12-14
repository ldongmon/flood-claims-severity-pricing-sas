# Sévérité des sinistres inondation NFIP : tarification sous SAS

**Question actuarielle :** sur quels critères connus à la souscription la sévérité d'un sinistre inondation varie-t-elle, et de combien ?

Le livrable est un jeu de **relativités tarifaires multiplicatives** (GLM gamma, lien log) sur le coût moyen d'un sinistre bâtiment.

## Pourquoi la sévérité et pas la fréquence
La base FEMA ne contient que des sinistres. Sans le fichier des polices (l'exposition), on ne peut pas calculer de fréquence. L'étude porte donc sur le coût **conditionnellement à la survenance d'un sinistre payé**.

## Données
- Source : OpenFEMA, [NFIP Redacted Claims v3](https://www.fema.gov/openfema-data-page/nfip-redacted-claims-v3) (API `https://www.fema.gov/api/open/v3/NfipClaims`), environ 2,7 millions de lignes.
- Remarque : l'ancien jeu `FimaNfipClaims` (v2) a été retiré par FEMA en 2026.

## Les quatre décisions actuarielles (documentées dans `docs/decisions.md`)
1. **Inflation** : déflation à une année de référence avec un indice de coût de construction.
2. **Censure** : un paiement égal à la garantie souscrite est un sinistre tronqué (`rightcensored=` dans PROC SEVERITY).
3. **Années catastrophe** : Katrina (2005), Sandy (2012), Harvey (2017).
4. **Sinistres à zéro** : la sévérité est modélisée conditionnellement à un paiement positif.

## Structure
| Programme | Contenu |
|---|---|
| `programmes/01_premier_contact_api.sas` | Premier appel à l'API (100 sinistres) |
| `programmes/02_extraction.sas` | Extraction complète par pages (macro, PROC APPEND) |
| `programmes/03_nettoyage.sas` | Entonnoir d'exclusions, regroupements (PROC FORMAT), indicateur de censure |
| `programmes/04_deflation.sas` | Inflation *(à venir)* |
| `programmes/05_annees_cat.sas` | Événements catastrophe *(à venir)* |
| `programmes/06_severite_univariee.sas` | PROC SEVERITY avec et sans censure *(à venir)* |
| `programmes/07_glm_relativites.sas` | PROC GENMOD *(à venir)* |
| `programmes/08_sinistres_graves.sas` | Seuil et Pareto *(à venir)* |

## Environnement
SAS OnDemand for Academics (SAS Studio).
