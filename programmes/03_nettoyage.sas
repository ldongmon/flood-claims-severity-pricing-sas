/*======================================================================
  Leçon 3 : nettoyer la base et documenter chaque exclusion
  Entrée  : NFIP.SINISTRES_BRUT    (leçon 2)
  Sorties : NFIP.SINISTRES_NETTOYES (sinistres retenus pour la sévérité)
            WORK.ENTONNOIR           (une ligne par sinistre, avec son motif)
======================================================================*/

/*----------------------------------------------------------------------
  ÉTAPE 0. Paramètres
----------------------------------------------------------------------*/
%let chemin = %sysget(HOME)/flood-claims-severity-pricing-sas;  /* votre dossier personnel + le projet */
options compress=yes;
libname nfip "&chemin/donnees";

/*----------------------------------------------------------------------
  ÉTAPE 1. Des formats pour regrouper les codes FEMA en modalités lisibles
----------------------------------------------------------------------*/
proc format;
  value occ_fmt
    1, 11             = 'Maison individuelle'
    2, 12             = '2 à 4 logements'
    3, 13, 15         = 'Immeuble ou copropriété'
    14                = 'Mobile home'
    16                = 'Logement en immeuble'
    4, 6, 17, 18, 19  = 'Non résidentiel'
    other             = 'Inconnu';

  value etages_fmt
    1     = '1 niveau'
    2     = '2 niveaux'
    3, 6  = '3 niveaux ou plus'
    4     = 'Demi-niveaux'
    5     = 'Mobile home'
    other = 'Inconnu';

  value soussol_fmt
    0     = 'Aucun'
    1, 2  = 'Sous-sol'
    3, 4  = 'Vide sanitaire'
    other = 'Inconnu';
run;

/*----------------------------------------------------------------------
  ÉTAPE 2. Une seule lecture de la base : regrouper, exclure, repérer la censure
----------------------------------------------------------------------*/
data nfip.sinistres_nettoyes (drop=motif_exclusion)
     work.entonnoir          (keep=motif_exclusion);

  set nfip.sinistres_brut;

  length motif_exclusion $45 groupe_occupation $30 groupe_etages $20
         groupe_sous_sol $20 groupe_zone $20;

  /* 2a. Regroupements à l'aide des formats */
  groupe_occupation = put(occupation, occ_fmt.);
  groupe_etages     = put(nb_etages,  etages_fmt.);
  groupe_sous_sol   = put(sous_sol,   soussol_fmt.);

  /* 2b. Zone inondable : la première lettre suffit */
  if      zone =: 'V'             then groupe_zone = 'V côtière';
  else if zone =: 'A'             then groupe_zone = 'A inondable';
  else if zone in: ('X','B','C')  then groupe_zone = 'X hors zone';
  else if zone =: 'D'             then groupe_zone = 'D non étudiée';
  else                                 groupe_zone = 'Inconnue';

  /* 2c. Les exclusions, dans un ordre fixe : chaque sinistre reçoit UN motif */
  if missing(paye_batiment)                          then motif_exclusion = '1. Montant bâtiment manquant';
  else if paye_batiment <= 0                         then motif_exclusion = '2. Paiement nul ou négatif';
  else if missing(garantie_batiment)
          or garantie_batiment <= 0                  then motif_exclusion = '3. Garantie absente ou nulle';
  else if paye_batiment > garantie_batiment + 1      then motif_exclusion = '4. Paiement supérieur à la garantie';
  else if occupation in (3, 13, 15)                  then motif_exclusion = '5. Immeuble ou copropriété';
  else if annee >= 2026                              then motif_exclusion = '6. Sinistre 2026 non développé';
  else                                                    motif_exclusion = '0. Retenu';

  /* 2d. Censure : un paiement qui atteint la garantie est un sinistre tronqué */
  if motif_exclusion = '0. Retenu' then
    censure = (paye_batiment >= 0.99 * garantie_batiment);

  /* 2e. Deux sorties */
  output work.entonnoir;                                   /* tous les sinistres  */
  if motif_exclusion = '0. Retenu' then output nfip.sinistres_nettoyes;   /* les retenus */
run;

/*----------------------------------------------------------------------
  ÉTAPE 3. L'entonnoir : combien de sinistres sortent, et pourquoi
----------------------------------------------------------------------*/
proc freq data=work.entonnoir;
  tables motif_exclusion / nocum;
  title "Entonnoir de nettoyage : d'où viennent les exclusions";
run;

/*----------------------------------------------------------------------
  ÉTAPE 4. Le portrait des sinistres retenus
----------------------------------------------------------------------*/
proc freq data=nfip.sinistres_nettoyes;
  tables groupe_zone groupe_occupation groupe_etages groupe_sous_sol censure / nocum;
  title "Répartition des sinistres retenus";
run;

proc means data=nfip.sinistres_nettoyes n mean median p99 max maxdec=0;
  class censure;
  var paye_batiment garantie_batiment;
  title "Sinistres censurés (1) et non censurés (0)";
run;

title;   /* on efface le titre pour la suite */
