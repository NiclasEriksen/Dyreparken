# Ukesbrevet: more variety (2026-12-06)

Built 2026-12-07: every ticked line and structure item (Menagerie/Letter.lua). Not built: "hours out with you"
(nothing measures time out without a timer). Section 8 holds lines written while building, for the new counts:
in the game already, ticked; edit or untick to change or drop them.

Audit as usual: tick `[x]` to accept, edit in place and add `(edited)`, leave unticked to drop. The pet writes in the
first person ("jeg", "vi", "du"). A group's variants keep its first line's placeholders (test 49). Generic lines avoid
body parts (paws, fur, wings): the letter comes from wisps, oozes and snakes too.

Today a letter is: an opening, one line each for places, bosses, playdates, wishes and points (when there were any),
"the best was {activity}", a line in its own voice, "Hilsen {pet}". Always in that order, one or two variants each,
so two letters read alike. Below: structure first (code), then lines.


## 1. Structure (code changes)

- [x] **Shuffle the middle.** The opening first and the voice and sign-off last; the lines between in a random order,
  so the bosses don't always come second.
- [x] **Joining words.** Now and then a body line starts with a joiner: "Og", "Dessuten", "Og så", "Ikke nok med det:"
  (a group `letter.join`, used at random on one or two lines, never the first one).
- [x] **Big weeks and small ones.** Each count has three sizes: one (`.one`, exists), some (the plain group), and many
  (`.many`, from a threshold per kind: 10 places, 10 bosses, 5 playdates, 5 wishes, 300 points). A week with 40 bosses
  shouldn't read like one with 2.
- [x] **At most N body lines.** With everything happening, pick the four biggest things (by how far over their
  "many" line they are) and leave the rest, so a busy week doesn't become a list. The rest can go in a PS.
- [x] **Compared with last week.** The last week's tally is kept already: "Vi så flere steder enn forrige uke!" /
  "Litt roligere enn forrige uke, men det var godt." (only when both weeks were whole).
- [x] **A PS now and then** (one letter in three): from something small in the week (a fall, a death, a dislike it
  met, the weather, the pet of the day, a new egg), or a plain one.
- [x] **The season and the date.** An opening or a PS by month (December snow, autumn leaves, summer), and its own
  letter on a holiday week (Winter Veil, Hallow's End...) or the week of its adoption day.
- [x] **The bond's tone.** Formal at Bekjent ("Kjære {owner}"), warmer at Bestevenn and up ("Kjæreste {owner}"),
  its own sign-off at Sjelevenn ("Din for alltid, {pet}"). The level the week ended at.
- [x] **More it can count** (each a new tally field and a line group): dungeons entered, quests done, fish caught, herbs
  and ore, flights and boat trips, jumps (in tens), hours out with you, the most-visited zone, deaths ("du falt om 3
  ganger, jeg var bekymret"), its dislikes met.


## 2. Openings (`letter.open`, `{owner}`; 3 today)

- [x] `letter.open.4` Hei igjen, {owner}!
- [x] `letter.open.5` {owner}! Jeg har så mye å fortelle.
- [x] `letter.open.6` Kjære, kjære {owner},
- [x] `letter.open.7` Til min {owner},
- [x] `letter.open.8` God helg, {owner}!
- [x] `letter.open.9` {owner}, sett deg ned. Dette blir et langt brev.
- [x] `letter.open.10` Hallo {owner}, det er meg igjen.

By bond level (new groups, the week's last level; else `letter.open`):
- [x] `letter.open.low.1` Til {owner}. Jeg kjenner deg ikke så godt ennå, men jeg prøver.
- [x] `letter.open.low.2` Hei {owner}. Det er rart å skrive brev, men her er det.
- [x] `letter.open.high.1` Kjæreste {owner},
- [x] `letter.open.high.2` Til den beste {owner} i hele Azeroth,


## 3. The week's things

New places (`letter.places`, `{n}`; 2 today)
- [x] `letter.places.3` {n} nye steder! Jeg har begynt å tegne et kart over alle.
- [x] `letter.places.4` Vi har vært på {n} steder vi aldri hadde sett før. Verden er større enn jeg trodde.
- [x] `letter.places.5` Jeg har sniffet på {n} nye steder denne uka. Alle luktet forskjellig.
- [x] `letter.places.one.2` Et helt nytt sted denne uka. Jeg vil tilbake dit en dag.
- [x] `letter.places.many.1` {n} nye steder på en uke! Jeg trenger nesten en ferie etter alt det.
- [x] `letter.places.many.2` Vi har reist så mye at jeg har mistet tellingen. Nei, vent: {n} steder.

Bosses (`letter.bosses`, `{n}`; 2 today)
- [x] `letter.bosses.3` {n} bosser falt denne uka. Jeg heiet på deg hver gang.
- [x] `letter.bosses.4` Du tok {n} bosser. Jeg tok ingen, men jeg så på veldig nøye.
- [x] `letter.bosses.5` {n} store, sinte bosser. Jeg er glad det var du som slåss.
- [x] `letter.bosses.one.2` En boss falt denne uka, og jeg var der. Jeg forteller alle om det.
- [x] `letter.bosses.many.1` {n} bosser! Jeg tror bossene har begynt å snakke om deg.
- [x] `letter.bosses.many.2` Jeg har sett {n} bosser falle på en uke. Er det noen igjen?

Playdates (`letter.plays`, `{n}`; 1 today)
- [x] `letter.plays.2` Jeg lekte med {n} andre dyr. Vi hadde det så gøy.
- [x] `letter.plays.3` {n} lekekamerater denne uka! Guilden er full av fine dyr.
- [x] `letter.plays.4` Jeg fikk leke {n} ganger. Hver gang var den beste.
- [x] `letter.plays.one.2` Jeg lekte med et annet dyr denne uka. Vi er venner nå, tror jeg.
- [x] `letter.plays.many.1` {n} lekedater! Jeg har flere venner enn deg nå.

Wishes (`letter.wishes`, `{n}`; 1 today)
- [x] `letter.wishes.2` Du oppfylte {n} av ønskene mine. Ingen er så snill som deg.
- [x] `letter.wishes.3` {n} ønsker gikk i oppfyllelse. Jeg må finne på nye.
- [x] `letter.wishes.one.2` Du oppfylte ønsket mitt en dag denne uka. Jeg husker det godt.
- [x] `letter.wishes.many.1` {n} ønsker oppfylt på en uke! Jeg begynner å tro at du leser tankene mine.

Points (`letter.points`, `{n}`; 1 today)
- [x] `letter.points.2` Vi fikk {n} båndpoeng sammen. Jeg kjenner at vi kommer nærmere hverandre.
- [x] `letter.points.3` Båndet vårt ble {n} poeng sterkere. Det merkes.
- [x] `letter.points.many.1` {n} båndpoeng på en uke! Snart kjenner vi hverandre ut og inn.

Loyalty points (`letter.loyal`, `{n}`; 1 today)
- [x] `letter.loyal.2` {n} lojalitetspoeng til denne uka. Jeg teller hvert eneste ett.
- [x] `letter.loyal.3` Vi samlet {n} lojalitetspoeng. Ikke at vi trenger poeng for å vite det.
- [x] `letter.loyal.many.1` {n} lojalitetspoeng! Ingen i hele guilden er like trofaste som oss.

The best of the week (`letter.best`, `{activity}`; 2 today)
- [x] `letter.best.3` Hvis jeg skal velge: {activity}. Det var best.
- [x] `letter.best.4` Jeg tenker fortsatt på {activity}. Det var så fint.
- [x] `letter.best.5` {activity} var høydepunktet. Uten tvil.

A quiet week (`letter.quiet`; 2 today)
- [x] `letter.quiet.3` Det skjedde ikke så mye denne uka. Jeg hvilte meg til neste.
- [x] `letter.quiet.4` En stille uke. Jeg savnet deg litt.
- [x] `letter.quiet.5` Vi var ikke så mye ute denne uka, men jeg tenkte på deg.

Compared with last week (new: `letter.more`, `letter.less`; no placeholders)
- [x] `letter.more.1` Vi gjorde mer enn forrige uke! Jeg er helt sliten, på en god måte.
- [x] `letter.more.2` Denne uka var travlere enn forrige. Jeg liker travle uker.
- [x] `letter.less.1` Litt roligere enn forrige uke. Det var godt å hvile.
- [x] `letter.less.2` Ikke like mye som forrige uke, men vi var sammen, og det er det viktigste.

Joiners (new: `letter.join`; used before a body line, lowercase what follows)
- [x] `letter.join.1` Og
- [x] `letter.join.2` Dessuten:
- [x] `letter.join.3` Og så:
- [x] `letter.join.4` Ikke nok med det:


## 4. The PS (new: `letter.ps`, from the week's small things)

- [x] `letter.ps.1` PS: Jeg gleder meg allerede til neste uke.
- [x] `letter.ps.2` PS: Ikke vis dette brevet til de andre dyrene.
- [x] `letter.ps.3` PS: Du er den beste.
- [x] `letter.ps.fall.1` PS: Du falt ned fra noe høyt denne uka. Pass bedre på deg selv.
- [x] `letter.ps.death.1` PS: Du døde {n} ganger. Jeg ble skikkelig redd.
- [x] `letter.ps.rain.1` PS: Det regnet en del. Jeg sier ikke mer.
- [x] `letter.ps.snow.1` PS: Snøen! Har du sett snøen?
- [x] `letter.ps.crown.1` PS: Jeg var dagens dyr i guilden en dag. Jeg har fortsatt kronen.
- [x] `letter.ps.egg.1` PS: Det skjedde noe helt spesielt denne uka. Du vet hva jeg mener.
- [x] `letter.ps.dislike.1` PS: Du vet hva jeg ikke liker. Det skjedde igjen.


## 5. Seasons and special weeks (new groups)

- [x] `letter.season.winter.1` Det har blitt kaldt ute. Jeg holder meg nær deg.
- [x] `letter.season.spring.1` Alt begynner å spire og gro. Jeg har sett minst tre blomster.
- [x] `letter.season.summer.1` Sola skinner lenge nå. Det beste med sommeren er lange kvelder ute.
- [x] `letter.season.autumn.1` Bladene faller. Jeg har prøvd å fange dem alle.
- [x] `letter.holiday.1` Denne uka var det {holiday}! Jeg feiret hele tiden.
- [x] `letter.adoptday.1` Denne uka er det et år siden jeg flyttet inn hos deg. Takk for at du valgte meg.


## 6. Sign-offs (new: `letter.sign` variants; one today)

- [x] `letter.sign.1` Hilsen {pet}
- [x] `letter.sign.2` Klem fra {pet}
- [x] `letter.sign.3` Din {pet}
- [x] `letter.sign.4` Med vennlig hilsen {pet} (det står i en bok at man skal skrive det)
- [x] `letter.sign.5` {pet}, som venter på deg
- [x] `letter.sign.high.1` Din for alltid, {pet}


## 7. More voices (`letter.voice.<trait>`; 15 of 39 traits today)

- [x] `letter.voice.reiseglad.1` Hvor skal vi reise neste uke? Jeg har pakket allerede.
- [x] `letter.voice.rampete.1` Jeg har ikke gjort noe galt denne uka. Nesten ikke.
- [x] `letter.voice.gronnfinger.1` Jeg har funnet en ny plante jeg vil vise deg.
- [x] `letter.voice.vannhund.1` Kan vi dra og fiske snart? Jeg drømmer om fisk.
- [x] `letter.voice.steinhard.1` Jeg er ikke redd for noe. Bare så du vet det.
- [x] `letter.voice.dansefot.1` Jeg har øvd på en ny dans. Du får se den neste uke.
- [x] `letter.voice.trofast.1` Uansett hva som skjer, så er jeg der. Hver eneste uke.
- [x] `letter.voice.dykker.1` Jeg savner vannet. Kan vi bade snart?
- [x] `letter.voice.ambisios.1` Neste uke skal vi gjøre enda mer. Jeg har en plan.
- [x] `letter.voice.helgedyr.1` Nå er det helg, og jeg har tenkt å nyte den.
- [x] `letter.voice.huleboer.1` Jeg liker de mørke gangene best. Kan vi dra inn i en grotte snart?
- [x] `letter.voice.friluftsdyr.1` Det beste er å være ute. Helst hele tiden.
- [x] `letter.voice.roverdyr.1` Jeg har kanskje lånt noe fra baggen din. Jeg gir det tilbake. Kanskje.
- [x] `letter.voice.ordensdyr.1` Jeg har ryddet i tankene mine. Alt er på plass nå.
- [x] `letter.voice.venneflokk.1` Hils alle vennene våre fra meg.
- [x] `letter.voice.vinterpels.1` Jeg håper det snør snart. Jeg elsker snø.
- [x] `letter.voice.solelsker.1` Jeg savner sola. Kan vi dra et sted der det er varmt?
- [ ] `letter.voice.tivolidyr.1` Når kommer Darkmoon Faire tilbake? Jeg vil prøve alle spillene. (rewritten: Tivolidyr is the
  trait that loves the Darkmoon Faire; "tivoli" read as nothing)
- [x] `letter.voice.balkos.1` Den beste kvelden var den ved bålet. Kan vi gjøre det igjen?
- [x] `letter.voice.skybaren.1` Jeg vil fly høyere neste uke. Helt opp til skyene.
- [x] `letter.voice.jeger.1` Jeg har sett spor etter noe stort. Vi bør undersøke det.
- [x] `letter.voice.handverker.1` Jeg har lyst til å lage noe sammen med deg.
- [x] `letter.voice.diplomat.1` Jeg har vært hyggelig mot alle hele uka. Det lønner seg.
- [x] `letter.voice.skattejeger.1` Jeg vet at det ligger en skatt et sted der ute. Vi finner den.

Second variants for the voices that exist:
- [x] `letter.voice.latsabb.2` Jeg skrev dette liggende. Det tok hele dagen.
- [x] `letter.voice.glupsk.2` PS: Har du noe godt i baggen?
- [x] `letter.voice.hoppetass.2` Jeg hoppet av glede da jeg skrev dette.
- [x] `letter.voice.kosete.2` Jeg sender en klem med dette brevet. Du merker den kanskje.
- [x] `letter.voice.eventyrlysten.2` Neste uke vil jeg se noe ingen har sett før.
- [x] `letter.voice.nattugle.2` Det er midt på natta nå. Alle andre sover. Bare meg og deg.
- [x] `letter.voice.pratsom.2` Det var mye mer jeg ville si, men jeg sparer det til i morgen.


## 8. Lines for the new counts (written while building, 2026-12-07; in the game, to check)

Dungeons (`letter.dungeons`, `{n}`; many from 5)
- [x] `letter.dungeons.1` Vi var i {n} dungeons. Det var mørkt og spennende.
- [x] `letter.dungeons.2` {n} dungeons! Jeg holdt meg tett inntil deg i alle sammen.
- [x] `letter.dungeons.one.1` Vi var i en dungeon denne uka. Jeg var modig. Nesten hele tiden.
- [x] `letter.dungeons.many.1` {n} dungeons på en uke. Jeg vet ikke lenger hvordan sola ser ut.

Quests (`letter.quests`; many from 30)
- [x] `letter.quests.1` Vi gjorde {n} quests. Alle ble så glade for hjelpen.
- [x] `letter.quests.2` {n} quests! Jeg hjalp til med alle sammen, på min måte.
- [x] `letter.quests.one.1` Vi gjorde en quest. Den var viktig, tror jeg.
- [x] `letter.quests.many.1` {n} quests på en uke. Hele Azeroth skylder oss en tjeneste nå.

Fish (`letter.fish`; many from 30)
- [x] `letter.fish.1` Du fikk {n} fisk. Jeg luktet på alle sammen.
- [x] `letter.fish.2` {n} fisk denne uka! Jeg satt ved siden av deg og ventet.
- [x] `letter.fish.one.1` Du fikk en fisk. Den var fin.
- [x] `letter.fish.many.1` {n} fisk! Jeg tror sjøen er tom nå.

Herbs, ore and skins together (`letter.gather`; many from 40)
- [x] `letter.gather.1` Vi samlet {n} ting fra naturen. Jeg fant noen av dem først.
- [x] `letter.gather.2` {n} urter, steiner og skinn. Baggen din er tung nå.
- [x] `letter.gather.one.1` Vi plukket med oss noe fra naturen. Jeg passet på det.
- [x] `letter.gather.many.1` {n} ting samlet på en uke! Vi kunne åpnet butikk.

Flights, boats and zeppelins (`letter.trips`; many from 8)
- [x] `letter.trips.1` Vi reiste {n} ganger med fly, båt eller zeppeliner.
- [x] `letter.trips.2` {n} turer gjennom lufta og over havet. Jeg har sett så mye.
- [x] `letter.trips.one.1` Vi tok en lang tur denne uka. Jeg så ut hele veien.
- [x] `letter.trips.many.1` {n} reiser! Jeg vet ikke helt hvor vi bor lenger.

Jumps (`letter.jumps`, `{n}` in tens: "{n}0"; many from 50, 500 jumps)
- [x] `letter.jumps.1` Vi hoppet over {n}0 ganger. Jeg telte.
- [x] `letter.jumps.one.1` Vi hoppet litt denne uka. Det var gøy.
- [x] `letter.jumps.many.1` Mer enn {n}0 hopp! Jeg er fortsatt litt svimmel.

The week's most visited place (`letter.zone`, `{zone}`; from 10 things done there)
- [x] `letter.zone.1` Vi var mest i {zone}. Jeg begynner å føle meg hjemme der.
- [x] `letter.zone.2` {zone} var stedet vårt denne uka. Jeg kjenner hver busk der nå.

