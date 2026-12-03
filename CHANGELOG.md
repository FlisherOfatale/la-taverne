# La Taverne 1.6.0

*2026-12-02*

## English

### New
- **Activities:** groups that aren't dungeons. When creating a group, pick **Dungeon** or **Activity**: an activity has a type (Quests, World boss, Farm, PvP, Other) with its icon, a title, a zone if you like, and any size from 2 to 40 (above 5, a raid). "Other (see note)" is now the Other activity. Players on 1.4.0 or 1.5.0 see activities as "Other (see note)" with their title.
- **Zone calls:** ask for help where you are: **Help: hard quest / elite**, **Help: under attack (PvP)**, **Campfire / buffs** or **Looking for a quest partner**. Make one from the round button on the map, the lynx tab's menu, the minimap button's menu, a key binding or `/taverne call`. Your guild and the allied guilds see an icon on your dot (hover for the call, click to whisper you); players in that zone get a chat line with a [Map] link. A call ends after 3 or 10 minutes, when you cancel it, or when you leave the zone. To skip the chat lines: **Options > Alerts**.
- **Professions:** under the recipe picked, its reagents: how many your bags hold over how many it needs (green when you have enough; every quality of a reagent counts). Hover one for the item, shift-click to link it. The recipe tooltips list them too. Whisper says you have the materials when your bags hold them all. Thanks to Flisher.
- **Alliance:** check a player with the game's /who, proof no player can fake. Right-click a player for **Check with /who**; an allied relay not checked yet gets a **Check identity** button. Thanks to Flisher.
- **Recruiting from an alt outside the alliance:** a character with no guild (or in a guild outside the alliance) can look for a recruiter of an allied guild, using the alliance another character of yours saw (same realm and faction, in the last 14 days). It only listens, then you whisper the recruiter. A request can be stopped from any character (also `/taverne recruit stop`).

### Changes
- Group list: the filters always show, on two lines: **All / Dungeons / Activities** with one menu of dungeons or activity types, then **Needs one of my roles**, **At my level**, **In my zone** (activities) and **Reset**. The Filters button is gone.
- Create form: the size is in the Looking for row (arrows, Shift for 5 at a time, the mouse wheel, or typed); "Default" is now **Recommended roles**. The zone field suggests zones with their level range.
- **Options > Alerts:** **Tell me about new activities**: all, only in my zone, or none.
- Recruiting: while you're available to recruit, you see yourself in **Recruiting now**, marked "(you)". "Looking for a guild" is now **Looking for a recruiter**.
- La Taverne's hidden channels no longer take /1 after a loading screen: they move after the game's channels (General stays /1), each channel keeping its colour.
- Map: **Flash my group** sits in the corner when there's no zone call button.

### Fixes
- No more errors in boss fights from allied guild chat lines ("secret string value", execution tainted by La Taverne).
- An allied chat line with several recipe or item links was cut off and showed codes at the end.
- Allied chat lines go through spam filter addons like guild lines do, and look like guild lines with chat addons that replace the game's chat.
- No more "joined channel" or "left channel" lines for La Taverne's hidden channels.
- Guild relay: a relay the allied guilds didn't hear kept the job; its guildmates now tell it, and it hands over.
- Updated developer tools.

## Français

### Nouveautés
- **Activités :** des groupes qui ne sont pas des donjons. En créant un groupe, choisissez **Donjon** ou **Activité** : une activité a un type (Quêtes, Boss mondial, Farm, JcJ, Autre) avec son icône, un titre, une zone si vous voulez, et une taille de 2 à 40 (au-delà de 5, un raid). « Autre (voir la note) » devient l'activité Autre. Les joueurs en 1.4.0 ou 1.5.0 voient les activités comme « Autre (voir la note) » avec leur titre.
- **Appels de zone :** demandez de l'aide là où vous êtes : **Aide : quête difficile / élite**, **Aide : on m'attaque (JcJ)**, **Feu de camp / buffs** ou **Cherche un partenaire de quête**. Lancez-en un avec le bouton rond sur la carte, le menu de l'onglet lynx, le menu du bouton de la minicarte, un raccourci ou `/taverne call`. Votre guilde et les guildes alliées voient une icône sur votre point (survolez pour l'appel, cliquez pour vous chuchoter) ; les joueurs de cette zone ont une ligne dans le chat avec un lien [Carte]. Un appel se termine après 3 ou 10 minutes, quand vous l'annulez, ou quand vous quittez la zone. Pour ne pas avoir les lignes dans le chat : **Options > Alertes**.
- **Métiers :** sous la recette choisie, ses composants : combien vos sacs en contiennent sur combien il en faut (en vert quand vous en avez assez ; toutes les qualités d'un composant comptent). Survolez-en un pour l'objet, Maj-clic pour le lier. Les infobulles des recettes les listent aussi. Chuchoter dit que vous avez les composants quand vos sacs les contiennent tous. Merci à Flisher.
- **Alliance :** vérifiez un joueur avec le /who du jeu, une preuve qu'aucun joueur ne peut falsifier. Clic droit sur un joueur pour **Vérifier avec /who** ; un relais allié pas encore vérifié a un bouton **Vérifier l'identité**. Merci à Flisher.
- **Recruter depuis un alt hors de l'alliance :** un personnage sans guilde (ou dans une guilde hors de l'alliance) peut chercher un recruteur d'une guilde alliée, grâce à l'alliance qu'un autre de vos personnages a vue (même royaume et faction, dans les 14 derniers jours). Il ne fait qu'écouter, puis vous chuchotez au recruteur. Une demande peut être arrêtée depuis n'importe quel personnage (aussi `/taverne recruit stop`).

### Changements
- Liste des groupes : les filtres sont toujours affichés, sur deux lignes : **Tous / Donjons / Activités** avec un seul menu de donjons ou de types d'activité, puis **Besoin d'un de mes rôles**, **À mon niveau**, **Dans ma zone** (activités) et **Réinitialiser**. Le bouton Filtres disparaît.
- Formulaire de création : la taille est dans la ligne Recherche (flèches, Maj pour 5 à la fois, la molette, ou tapée) ; « Par défaut » devient **Rôles recommandés**. Le champ de zone suggère les zones avec leur tranche de niveau.
- **Options > Alertes :** **M'avertir des nouvelles activités** : toutes, seulement dans ma zone, ou aucune.
- Recrutement : quand vous êtes disponible pour recruter, vous vous voyez dans **Recrutent en ce moment**, marqué « (vous) ». « Cherche une guilde » devient **Cherche un recruteur**.
- Les canaux cachés de La Taverne ne prennent plus le /1 après un écran de chargement : ils passent après les canaux du jeu (Général reste /1), chaque canal gardant sa couleur.
- Carte : **Faire clignoter mon groupe** se place dans le coin quand il n'y a pas de bouton d'appel de zone.

### Corrections
- Plus d'erreurs en combat de boss à cause des lignes de chat des guildes alliées (« secret string value », exécution corrompue par La Taverne).
- Une ligne de chat alliée avec plusieurs liens de recettes ou d'objets était coupée et affichait des codes à la fin.
- Les lignes de chat alliées passent par les addons de filtre anti-spam comme les lignes de guilde, et ressemblent aux lignes de guilde avec les addons qui remplacent le chat du jeu.
- Plus de lignes « a rejoint le canal » ou « a quitté le canal » pour les canaux cachés de La Taverne.
- Relais de guilde : un relais que les guildes alliées n'entendaient pas gardait le rôle ; les membres de sa guilde le lui disent maintenant, et il passe la main.
- Mise à jour des outils de développement.
