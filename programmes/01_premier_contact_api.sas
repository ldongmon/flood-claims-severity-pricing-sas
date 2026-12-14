/*=====================================================================
  Leçon 1 : premier contact avec l'API OpenFEMA
  Objectif : lire 100 sinistres NFIP et calculer une première statistique.
  Environnement : SAS OnDemand for Academics (SAS Studio)
=====================================================================*/

/* 1. Un fichier temporaire pour recevoir la réponse de l'API */
filename reponse temp;

/* 2. On interroge l'API : 100 sinistres, 8 colonnes seulement.
      Les guillemets simples évitent que SAS interprète & et $. */
proc http
  url='https://www.fema.gov/api/open/v3/NfipClaims?$top=100&$select=dateOfLoss,yearOfLoss,state,ratedFloodZone,occupancyType,amountPaidOnBuildingClaim,amountPaidOnContentsClaim,totalBuildingInsuranceCoverage'
  method="GET" out=reponse;
run;

/* 3. Le moteur JSON présente la réponse comme une bibliothèque de tables */
libname fema json fileref=reponse;

/* 4. On copie la table des sinistres dans WORK (espace temporaire) */
data work.sinistres;
  set fema.nfipclaims;
run;

/* 5. Les 10 premières lignes */
proc print data=work.sinistres(obs=10);
run;

/* 6. Première statistique de sévérité : le coût bâtiment */
proc means data=work.sinistres n mean median max;
  var amountPaidOnBuildingClaim;
run;
