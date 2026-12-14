/*======================================================================
  Leçon 2 : extraire toute la base des sinistres NFIP, page par page
  Environnement : SAS OnDemand for Academics (SAS Studio)
  Sortie : table permanente NFIP.SINISTRES_BRUT dans le dossier donnees/
======================================================================*/

/*----------------------------------------------------------------------
  ÉTAPE 0. Paramètres (la seule partie à modifier)
----------------------------------------------------------------------*/
%let chemin      = /home/uXXXXXXXX/flood-claims-severity-pricing-sas;  /* À ADAPTER : clic droit sur le dossier > Propriétés */
%let taille_page = 10000;   /* lignes demandées à chaque appel de l'API            */
%let mode_test   = 1;       /* 1 = 3 pages seulement (essai) ; 0 = toute la base   */

options compress=yes;       /* compresse les tables sur le disque (quota ODA 5 Go) */
options dlcreatedir;        /* crée le dossier de la bibliothèque s'il n'existe pas */

libname nfip "&chemin/donnees";   /* bibliothèque permanente */

/* Les colonnes à demander à l'API */
%let champs = id,dateOfLoss,yearOfLoss,state,ratedFloodZone,occupancyType,numberOfFloorsInTheInsuredBuilding,basementEnclosureCrawlspaceType,foundationType,amountPaidOnBuildingClaim,amountPaidOnContentsClaim,buildingDamageAmount,totalBuildingInsuranceCoverage,totalContentsInsuranceCoverage,buildingDeductibleCode,nonPaymentReasonBuilding,floodEvent,eventDesignationNumber,ficoNumber;

/*----------------------------------------------------------------------
  ÉTAPE 1. Vérifier les noms de variables (noms SAS limités à 32 caractères)
----------------------------------------------------------------------*/
filename essai temp;
proc http
  url="https://www.fema.gov/api/open/v3/NfipClaims?$top=5&$select=&champs"
  method="GET" out=essai;
run;
libname essai json fileref=essai;

proc contents data=essai.nfipclaims varnum;
run;
/* numberOfFloorsInTheInsuredBuilding (34 caractères) devient
   numberOfFloorsInTheInsuredBuildi (32 caractères) : vérifié sur ODA le 14/12/2026. */

/*----------------------------------------------------------------------
  ÉTAPE 2. Combien de sinistres, donc combien de pages ?
----------------------------------------------------------------------*/
filename compte temp;
proc http
  url="https://www.fema.gov/api/open/v3/NfipClaims?$top=1&$select=id&$inlinecount=allpages"
  method="GET" out=compte;
run;
libname compte json fileref=compte;

data _null_;
  set compte.metadata;
  call symputx('nb_lignes', count);
run;

%let nb_pages = %sysevalf(&nb_lignes / &taille_page, ceil);
%put NOTE: &nb_lignes sinistres, soit &nb_pages pages de &taille_page lignes.;

/*----------------------------------------------------------------------
  ÉTAPE 3. La macro qui lit une page, la nettoie et l'ajoute à la base
----------------------------------------------------------------------*/
%macro extraire;
  %local p skip derniere;

  /* En mode test, on s'arrête à 3 pages */
  %if &mode_test = 1 %then %let derniere = 2;
  %else %let derniere = %eval(&nb_pages - 1);

  /* On repart d'une base vide pour ne jamais compter deux fois */
  proc datasets lib=nfip nolist;
    delete sinistres_brut;
  quit;

  %do p = 0 %to &derniere;
    %let skip = %eval(&p * &taille_page);

    /* 3a. Télécharger la page */
    filename page temp;
    proc http
      url="https://www.fema.gov/api/open/v3/NfipClaims?$top=&taille_page.&$skip=&skip.&$orderby=id&$select=&champs"
      method="GET" out=page;
    run;
    libname page json fileref=page;

    /* 3b. Imposer nos noms et nos types */
    data work.page;
      set page.nfipclaims;

      length id_sinistre $20 etat $2 zone $5 fondation $2 code_franchise $2
             motif_non_paiement $2 evenement $100 edn $10;

      /* Textes */
      id_sinistre        = cats(id);
      etat               = cats(state);
      zone               = upcase(cats(ratedFloodZone));
      fondation          = cats(foundationType);
      code_franchise     = cats(buildingDeductibleCode);
      motif_non_paiement = cats(nonPaymentReasonBuilding);
      evenement          = cats(floodEvent);
      edn                = cats(eventDesignationNumber);

      /* Un numérique manquant devient "." : on le remplace par un blanc */
      array textes {*} id_sinistre etat zone fondation code_franchise
                       motif_non_paiement evenement edn;
      do i = 1 to dim(textes);
        if textes{i} = '.' then textes{i} = ' ';
      end;

      /* Le motif est un code à 2 caractères : "97", mais aussi "01".
         Si le moteur JSON l'a lu comme un nombre, "01" est devenu 1 : on remet le zéro. */
      if lengthn(motif_non_paiement) = 1 then motif_non_paiement = cats('0', motif_non_paiement);

      /* Nombres */
      annee             = input(cats(yearOfLoss), ?? 8.);
      occupation        = input(cats(occupancyType), ?? 8.);
      nb_etages         = input(cats(numberOfFloorsInTheInsuredBuildi), ?? 8.);
      sous_sol          = input(cats(basementEnclosureCrawlspaceType), ?? 8.);
      paye_batiment     = input(cats(amountPaidOnBuildingClaim), ?? 32.);
      paye_contenu      = input(cats(amountPaidOnContentsClaim), ?? 32.);
      degats_batiment   = input(cats(buildingDamageAmount), ?? 32.);
      garantie_batiment = input(cats(totalBuildingInsuranceCoverage), ?? 32.);
      garantie_contenu  = input(cats(totalContentsInsuranceCoverage), ?? 32.);
      fico              = input(cats(ficoNumber), ?? 8.);

      /* Date : "1978-01-26T00:00:00.000Z" -> une vraie date SAS */
      date_sinistre = input(substrn(cats(dateOfLoss), 1, 10), ?? yymmdd10.);
      format date_sinistre ddmmyy10.;

      keep id_sinistre date_sinistre annee etat zone occupation nb_etages
           sous_sol fondation paye_batiment paye_contenu degats_batiment
           garantie_batiment garantie_contenu code_franchise
           motif_non_paiement evenement edn fico;
    run;

    /* 3c. Ajouter la page à la base permanente */
    proc append base=nfip.sinistres_brut data=work.page;
    run;

    /* 3d. Ranger avant la page suivante */
    libname page clear;
    filename page clear;

    %put NOTE: page %eval(&p + 1) terminée (sur %eval(&derniere + 1)).;
  %end;
%mend extraire;

/*----------------------------------------------------------------------
  ÉTAPE 4. Lancer l'extraction
----------------------------------------------------------------------*/
%extraire

/*----------------------------------------------------------------------
  ÉTAPE 5. Contrôler le résultat
----------------------------------------------------------------------*/
proc contents data=nfip.sinistres_brut varnum;
run;

proc means data=nfip.sinistres_brut n nmiss min mean median max maxdec=0;
  var annee paye_batiment paye_contenu garantie_batiment;
run;
