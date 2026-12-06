# Ukesbrevet: more variety (2026-12-06)

Audit as usual: tick `[x]` to accept, edit in place and add `(edited)`, leave unticked to drop. The pet writes in the
first person ("jeg", "vi", "du"). A group's variants keep its first line's placeholders (test 49). Generic lines avoid
body parts (paws, fur, wings): the letter comes from wisps, oozes and snakes too.

Today a letter is: an opening, one line each for places, bosses, playdates, wishes and points (when there were any),
"the best was {activity}", a line in its own voice, "Hilsen {pet}". Always in that order, one or two variants each,
so two letters read alike. Below: structure first (code), then lines.


## 1. Structure (code changes)

- [ ] **Shuffle the middle.** The opening first and the voice and sign-off last; the lines between in a random order,
  so the bosses don't always come second.
- [ ] **Joining words.** Now and then a body line starts with a joiner: "Og", "Dessuten", "Og så", "Ikke nok med det:"
  (a group `letter.join`, used at random on one or two lines, never the first one).
- [ ] **Big weeks and small ones.** Each count has three sizes: one (`.one`, exists), some (the plain group), and many
  (`.many`, from a threshold per kind: 10 places, 10 bosses, 5 playdates, 5 wishes, 300 points). A week with 40 bosses
  shouldn't read like one with 2.
- [ ] **At most N body lines.** With everything happening, pick the four biggest things (by how far over their
  "many" line they are) and leave the rest, so a busy week doesn't become a list. The rest can go in a PS.
- [ ] **Compared with last week.** The last week's tally is kept already: "Vi så flere steder enn forrige uke!" /
  "Litt roligere enn forrige uke, men det var godt." (only when both weeks were whole).
- [ ] **A PS now and then** (one letter in three): from something small in the week (a fall, a death, a dislike it
  met, the weather, the pet of the day, a new egg), or a plain one.
- [ ] **The season and the date.** An opening or a PS by month (December snow, autumn leaves, summer), and its own
  letter on a holiday week (Winter Veil, Hallow's End...) or the week of its adoption day.
- [ ] **The bond's tone.** Formal at Bekjent ("Kjære {owner}"), warmer at Bestevenn and up ("Kjæreste {owner}"),
  its own sign-off at Sjelevenn ("Din for alltid, {pet}"). The level the week ended at.
- [ ] **More it can count** (each a new tally field and a line group): dungeons entered, quests done, fish caught, herbs
  and ore, flights and boat trips, jumps (in tens), hours out with you, the most-visited zone, deaths ("du falt om 3
  ganger, jeg var bekymret"), its dislikes met.


## 2. Openings (`letter.open`, `{owner}`; 3 today)

- [ ] `letter.open.4` Hei igjen, {owner}!
- [ ] `letter.open.5` {owner}! Jeg har så mye å fortelle.
- [ ] `letter.open.6` Kjære, kjære {owner},
- [ ] `letter.open.7` Til min {owner},
- [ ] `letter.open.8` God søndag, {owner}!
- [ ] `letter.open.9` {owner}, sett deg ned. Dette blir et langt brev.
- [ ] `letter.open.10` Hallo {owner}, det er meg igjen.

By bond level (new groups, the week's last level; else `letter.open`):
- [ ] `letter.open.low.1` Til {owner}. Jeg kjenner deg ikke så godt ennå, men jeg prøver.
- [ ] `letter.open.low.2` Hei {owner}. Det er rart å skrive brev, men her er det.
- [ ] `letter.open.high.1` Kjæreste {owner},
- [ ] `letter.open.high.2` Til den beste {owner} i hele Azeroth,


## 3. The week's things

New places (`letter.places`, `{n}`; 2 today)
- [ ] `letter.places.3` {n} nye steder! Jeg har begynt å tegne et kart over alle.
- [ ] `letter.places.4` Vi har vært på {n} steder vi aldri hadde sett før. Verden er større enn jeg trodde.
- [ ] `letter.places.5` Jeg har sniffet på {n} nye steder denne uka. Alle luktet forskjellig.
- [ ] `letter.places.one.2` Et helt nytt sted denne uka. Jeg vil tilbake dit en dag.
- [ ] `letter.places.many.1` {n} nye steder på en uke! Jeg trenger nesten en ferie etter alt det.
- [ ] `letter.places.many.2` Vi har reist så mye at jeg har mistet tellingen. Nei, vent: {n} steder.

Bosses (`letter.bosses`, `{n}`; 2 today)
- [ ] `letter.bosses.3` {n} bosser falt denne uka. Jeg heiet på deg hver gang.
- [ ] `letter.bosses.4` Du tok {n} bosser. Jeg tok ingen, men jeg så på veldig nøye.
- [ ] `letter.bosses.5` {n} store, sinte bosser. Jeg er glad det var du som slåss.
- [ ] `letter.bosses.one.2` En boss falt denne uka, og jeg var der. Jeg forteller alle om det.
- [ ] `letter.bosses.many.1` {n} bosser! Jeg tror bossene har begynt å snakke om deg.
- [ ] `letter.bosses.many.2` Jeg har sett {n} bosser falle på en uke. Er det noen igjen?

Playdates (`letter.plays`, `{n}`; 1 today)
- [ ] `letter.plays.2` Jeg lekte med {n} andre dyr. Vi hadde det så gøy.
- [ ] `letter.plays.3` {n} lekekamerater denne uka! Guilden er full av fine dyr.
- [ ] `letter.plays.4` Jeg fikk leke {n} ganger. Hver gang var den beste.
- [ ] `letter.plays.one.2` Jeg lekte med et annet dyr denne uka. Vi er venner nå, tror jeg.
- [ ] `letter.plays.many.1` {n} lekedater! Jeg har flere venner enn du nå.

Wishes (`letter.wishes`, `{n}`; 1 today)
- [ ] `letter.wishes.2` Du oppfylte {n} av ønskene mine. Ingen er så snill som deg.
- [ ] `letter.wishes.3` {n} ønsker gikk i oppfyllelse. Jeg må finne på nye.
- [ ] `letter.wishes.one.2` Du oppfylte ønsket mitt en dag denne uka. Jeg husker det godt.
- [ ] `letter.wishes.many.1` {n} ønsker oppfylt på en uke! Jeg begynner å tro at du leser tankene mine.

Points (`letter.points`, `{n}`; 1 today)
- [ ] `letter.points.2` Vi fikk {n} båndpoeng sammen. Jeg kjenner at vi kommer nærmere hverandre.
- [ ] `letter.points.3` Båndet vårt ble {n} poeng sterkere. Det merkes.
- [ ] `letter.points.many.1` {n} båndpoeng på en uke! Snart kjenner vi hverandre ut og inn.

Loyalty points (`letter.loyal`, `{n}`; 1 today)
- [ ] `letter.loyal.2` {n} lojalitetspoeng til denne uka. Jeg teller hvert eneste ett.
- [ ] `letter.loyal.3` Vi samlet {n} lojalitetspoeng. Ikke at vi trenger poeng for å vite det.
- [ ] `letter.loyal.many.1` {n} lojalitetspoeng! Ingen i hele guilden er like trofaste som oss.

The best of the week (`letter.best`, `{activity}`; 2 today)
- [ ] `letter.best.3` Hvis jeg skal velge: {activity}. Det var best.
- [ ] `letter.best.4` Jeg tenker fortsatt på {activity}. Det var så fint.
- [ ] `letter.best.5` {activity} var høydepunktet. Uten tvil.

A quiet week (`letter.quiet`; 2 today)
- [ ] `letter.quiet.3` Det skjedde ikke så mye denne uka. Jeg hvilte meg til neste.
- [ ] `letter.quiet.4` En stille uke. Jeg savnet deg litt.
- [ ] `letter.quiet.5` Vi var ikke så mye ute denne uka, men jeg tenkte på deg.

Compared with last week (new: `letter.more`, `letter.less`; no placeholders)
- [ ] `letter.more.1` Vi gjorde mer enn forrige uke! Jeg er helt sliten, på en god måte.
- [ ] `letter.more.2` Denne uka var travlere enn forrige. Jeg liker travle uker.
- [ ] `letter.less.1` Litt roligere enn forrige uke. Det var godt å hvile.
- [ ] `letter.less.2` Ikke like mye som forrige uke, men vi var sammen, og det er det viktigste.

Joiners (new: `letter.join`; used before a body line, lowercase what follows)
- [ ] `letter.join.1` Og
- [ ] `letter.join.2` Dessuten:
- [ ] `letter.join.3` Og så:
- [ ] `letter.join.4` Ikke nok med det:


## 4. The PS (new: `letter.ps`, from the week's small things)

- [ ] `letter.ps.1` PS: Jeg gleder meg allerede til neste uke.
- [ ] `letter.ps.2` PS: Ikke vis dette brevet til de andre dyrene.
- [ ] `letter.ps.3` PS: Du er den beste.
- [ ] `letter.ps.fall.1` PS: Du falt ned fra noe høyt denne uka. Pass bedre på deg selv.
- [ ] `letter.ps.death.1` PS: Du døde {n} ganger. Jeg ble skikkelig redd.
- [ ] `letter.ps.rain.1` PS: Det regnet en del. Jeg sier ikke mer.
- [ ] `letter.ps.snow.1` PS: Snøen! Har du sett snøen?
- [ ] `letter.ps.crown.1` PS: Jeg var dagens dyr i guilden en dag. Jeg har fortsatt kronen.
- [ ] `letter.ps.egg.1` PS: Det skjedde noe helt spesielt denne uka. Du vet hva jeg mener.
- [ ] `letter.ps.dislike.1` PS: Du vet hva jeg ikke liker. Det skjedde igjen.


## 5. Seasons and special weeks (new groups)

- [ ] `letter.season.winter.1` Det har blitt kaldt ute. Jeg holder meg nær deg.
- [ ] `letter.season.spring.1` Alt begynner å gro. Jeg har sett minst tre blomster.
- [ ] `letter.season.summer.1` Sola skinner lenge nå. Det beste med sommeren er lange kvelder ute.
- [ ] `letter.season.autumn.1` Bladene faller. Jeg har prøvd å fange dem alle.
- [ ] `letter.holiday.1` Denne uka var det {holiday}! Jeg feiret hele tiden.
- [ ] `letter.adoptday.1` Denne uka er det et år siden jeg flyttet inn hos deg. Takk for at du valgte meg.


## 6. Sign-offs (new: `letter.sign` variants; one today)

- [ ] `letter.sign.1` Hilsen {pet}
- [ ] `letter.sign.2` Klem fra {pet}
- [ ] `letter.sign.3` Din {pet}
- [ ] `letter.sign.4` Med vennlig hilsen {pet} (det står i en bok at man skal skrive det)
- [ ] `letter.sign.5` {pet}, som venter på deg
- [ ] `letter.sign.high.1` Din for alltid, {pet}


## 7. More voices (`letter.voice.<trait>`; 15 of 39 traits today)

- [ ] `letter.voice.reiseglad.1` Hvor skal vi reise neste uke? Jeg har pakket allerede.
- [ ] `letter.voice.rampete.1` Jeg har ikke gjort noe galt denne uka. Nesten ikke.
- [ ] `letter.voice.gronnfinger.1` Jeg har funnet en ny plante jeg vil vise deg.
- [ ] `letter.voice.vannhund.1` Kan vi dra og fiske snart? Jeg drømmer om fisk.
- [ ] `letter.voice.steinhard.1` Jeg er ikke redd for noe. Bare så du vet det.
- [ ] `letter.voice.dansefot.1` Jeg har øvd på en ny dans. Du får se den neste uke.
- [ ] `letter.voice.trofast.1` Uansett hva som skjer, så er jeg der. Hver eneste uke.
- [ ] `letter.voice.dykker.1` Jeg savner vannet. Kan vi bade snart?
- [ ] `letter.voice.ambisios.1` Neste uke skal vi gjøre enda mer. Jeg har en plan.
- [ ] `letter.voice.helgedyr.1` Nå er det helg, og jeg har tenkt å nyte den.
- [ ] `letter.voice.huleboer.1` Jeg liker de mørke gangene best. Kan vi dra inn i en grotte snart?
- [ ] `letter.voice.friluftsdyr.1` Det beste er å være ute. Helst hele tiden.
- [ ] `letter.voice.roverdyr.1` Jeg har kanskje lånt noe fra baggen din. Jeg gir det tilbake. Kanskje.
- [ ] `letter.voice.ordensdyr.1` Jeg har ryddet i tankene mine. Alt er på plass nå.
- [ ] `letter.voice.venneflokk.1` Hils alle vennene våre fra meg.
- [ ] `letter.voice.vinterpels.1` Jeg håper det snør snart. Jeg elsker snø.
- [ ] `letter.voice.solelsker.1` Jeg savner sola. Kan vi dra et sted der det er varmt?
- [ ] `letter.voice.tivolidyr.1` Når kommer tivoliet tilbake? Jeg vil kjøre karusell.
- [ ] `letter.voice.balkos.1` Den beste kvelden var den ved bålet. Kan vi gjøre det igjen?
- [ ] `letter.voice.skybaren.1` Jeg vil fly høyere neste uke. Helt opp til skyene.
- [ ] `letter.voice.jeger.1` Jeg har sett spor etter noe stort. Vi bør undersøke det.
- [ ] `letter.voice.handverker.1` Jeg har lyst til å lage noe sammen med deg.
- [ ] `letter.voice.diplomat.1` Jeg har vært hyggelig mot alle hele uka. Det lønner seg.
- [ ] `letter.voice.skattejeger.1` Jeg vet at det ligger en skatt et sted der ute. Vi finner den.

Second variants for the voices that exist:
- [ ] `letter.voice.latsabb.2` Jeg skrev dette liggende. Det tok hele dagen.
- [ ] `letter.voice.glupsk.2` PS: Har du noe godt i baggen?
- [ ] `letter.voice.hoppetass.2` Jeg hoppet av glede da jeg skrev dette.
- [ ] `letter.voice.kosete.2` Jeg sender en klem med dette brevet. Du merker den kanskje.
- [ ] `letter.voice.eventyrlysten.2` Neste uke vil jeg se noe ingen har sett før.
- [ ] `letter.voice.nattugle.2` Det er midt på natta nå. Alle andre sover. Bare meg og deg.
- [ ] `letter.voice.pratsom.2` Det var mye mer jeg ville si, men jeg sparer det til i morgen.
