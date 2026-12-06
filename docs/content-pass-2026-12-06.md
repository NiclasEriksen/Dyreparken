# Content and feature pass (2026-12-06)

Tick `[x]` to accept, edit in place and add `(edited)`, leave unticked to drop or have it rewritten. The pet is
"den". Lines keep the first variant's placeholders (test 49). Built 2026-12-06: everything ticked (Lekestund left
out). Changes on the way: the 42 jumps are 42 in a row (jumps are counted in tens, so a day's exact 42 can't be
read); the piano is once per character, not per pet; Skattejeger replaced the third trait of the Hyacinth Macaw,
Whiskers the Rat, the Shadowgale Squirrel and the Brown Ground Squirrel (the user's pick); the finer digest and
the loyalty backup needed no protocol bump.

How the lines were picked: `tools/chatter.lua`, 28 days, a max shaman (Prairie Dog) and a regular warrior (Panda
Cub), then the groups said on the most days with the fewest variants. Generic lines avoid body parts (paws, fur,
hair): they go to wisps, oozes and snakes too.


## 1. Three features

- [x] **Ukesbrevet (the weekly letter).** The first card open from Sunday evening on, your adopted pet "writes"
  a short letter on parchment (the Decor `parchmentpopup` art we already use for the loot toast): the week's new
  places, the bosses it saw fall, the playdates, the wish days, the loyalty or bond points, and one line in its
  own voice by its trait ("Latsabb: Jeg sov mest. Det var en fin uke."). Feeds on data that today only reaches
  the story and a tooltip (IDEAS: "data that never pays off"). Local, no wire. One letter a week, kept in the
  story so you can read old ones from the card's book.

- [x] **Skattekisten (the pet's treasures).** Now and then, after something it likes, the pet "brings you" a
  small trinket of the place: a feather in Feralas, a shell after a boat trip, a smooth stone from Mount Hyjal, an
  acorn in Ashenvale, a bit of soot from Blackrock. Flavor only, no items: a row of small icons on the card's
  back, each with where and when. About one a week; a zone's own trinket once per pet, so it becomes a little
  map of what you've done together. Zone table in Data/Zones.lua, art from the game's icons. A collection with
  an achievement ladder (10, 25, every zone's).

- [ ] **Lekestund (call a playdate).** `/dp lek` (or a button on Parken) posts one guild message, "Hjelp Plask
  tar med Timon til lekeplassen i Orgrimmar", and guildmates with the addon see a small pin on their pet frame
  for the next 15 minutes: "Lekestund i Orgrimmar (Hjelp Plask)". A playdate within that window gives both pets
  a little more and its own line. Playdates happen today, but only by chance and nobody knows; this makes them
  something you can ask for. One call per character an hour.


## 2. Thirty new variations (batch M)

Dagens dyr, your own (1 today; said on 96% of days in a guild of one, rarer in a real guild)
- [x] `today.mine.1` {pet} har fått krone på kortet i dag. Den bærer den med stolthet, litt på skakke.
- [x] `today.mine.2` Hele guilden hyller oss i dag: {pet} er dagens dyr! Kronen sitter fint.

A zeppelin (2 today)
- [x] `egg.luftskip.3` {pet} kjenner vinden i ansiktet og ser skyene fyke forbi.
- [x] `egg.luftskip.4` {pet} lurer på hvem som styrer zeppelinen, og om goblinen vet hva han driver med.

A boat (2 today)
- [x] `egg.seilas.3` {pet} speider etter land. Eller sjøormer. Helst land.
- [x] `egg.seilas.4` {pet} vugger i takt med bølgene og har nesten fått sjøbein.

Remembering a level (2 today; `{level}` the level's name, `{n}` the days)
- [x] `recall.level.3` {pet} mimrer: det er {n} dager siden båndet deres nådde {level}. Mye har skjedd siden.
- [x] `recall.level.4` {pet} prøver å telle. {n} dager siden båndet nådde {level}? Det kjennes ut som i går.

Ancestral Spirit (3 today, on 32% of a shaman's days)
- [x] `react.forfedre.4` {pet} holder pusten til den andre puster igjen.
- [x] `react.forfedre.5` {pet} lurer på om forfedrene dine var like flinke til dette som deg.

Bloodrage (3 today)
- [x] `react.blodraseri.4` {pet} holder seg et lite stykke unna til du har roet deg.

Intimidating Shout (3 today)
- [x] `react.brol.4` {pet} kjente brølet helt ned i magen.
- [x] `react.brol.5` {pet} så fiendene løpe sin vei. Den løp nesten selv også.

Stance dancing (3 today)
- [x] `react.stansdans.4` {pet} prøver å bytte stance den også. Det ser mest ut som snubling.

The campfire: sitting by it, near it, warm (3 each today)
- [x] `egg.baal.4` {pet} lytter til knitringen og blir helt døsig.
- [x] `egg.baalnaer.4` {pet} har sett et leirbål. Det er ikke lett å gå forbi.
- [x] `egg.baalnaer.5` {pet} stopper opp. Kjenner du lukta? Det er bål her et sted.
- [x] `egg.baalvarm.4` {pet} sitter så nær bålet som den tør.

Quests done, a milestone (3 today, `{n}`: how many)
- [x] `egg.oppdrag.4` {pet} har vært med på {n} quests. Den har begynt å kjenne igjen questgiverne.

A night in a sleeping bag (3 today)
- [x] `egg.sovepose.4` {pet} våkner helt krøllete etter en natt i soveposen.
- [x] `egg.sovepose.5` {pet} synes soveposen luktet litt rart, men sov godt likevel.

Astral Recall (3 today)
- [x] `react.astral.4` {pet} rakk akkurat å blunke, og så var dere hjemme.

Guild chat, disliked (3 today)
- [x] `dislike.chat.4` {pet} lurer på om guilden noen gang tar en pause fra pratingen.
- [x] `dislike.chat.5` {pet} gjesper demonstrativt hver gang guildchatten blinker.

A small fall (3 today)
- [x] `egg.stupliten.4` {pet} kommer bort for å sjekke at alt er i orden. Det er det.
- [x] `egg.stupliten.5` {pet} rister på hodet. Det hadde den klart med mer stil.

The liked activity, at a close bond (4 today)
- [x] `activity.liked.close.5` {pet} blir ekstra glad når det er deg den gjør dette med.
- [x] `activity.liked.close.6` {pet} har gjort dette mange ganger, men aldri så gøy som med deg.

An hour of quests (4 today)
- [x] `grind.quest.5` {pet} har sett så mange questgivere i dag at de begynner å se like ut.

A boss kill, disliked (4 today)
- [x] `dislike.boss.5` {pet} holdt seg helt stille til bossen falt. Den liker ikke sånt.


## 3. Three new interactions (things the pet reacts to)

- [x] **Someone emotes at you.** Another player's `/hug`, `/kiss`, `/wave`, `/bow` or `/cheer` with you as the
  target (CHAT_MSG_TEXT_EMOTE, your name in it): the pet notices, by nature. A Kjælen pet wants a hug too
  ("{pet} vil også ha en klem!"), a Venneflokk pet waves back, a Einstøing one hides. A guildmate's emote counts
  as `meet` for Venneflokk. Once a day per kind; nothing for emotes in a crowd unless it's at you.

- [x] **The repair bill.** At a vendor, `GetRepairAllCost()` read on MERCHANT_SHOW and again after you repair:
  a bill over a threshold (say 5 gold at 60, scaled by level) after a wipe or a death: "{pet} så hvor mye
  reparasjonen kostet og holdt seg for øynene." A Sjørøver counts the coins with you; an Ordensdyr thinks you
  should take better care of your things. Rare by nature, so a big bill is the moment.

- [x] **An auction sold.** The system line "A buyer has been found for your auction of %s." (ERR_AUCTION_SOLD_S),
  at a mailbox or anywhere: "{pet} er sikker på at det var den som forhandlet fram prisen." A Sjørøver likes it
  (counts as `gold`), a Håndverker is proud when it was something you made (the item in your crafting list).
  Once a day; on an auction-house day it could be dozens.


## 4. Five updates to families, traits, likes and dislikes

- [x] **Mechanical pets dislike rain** (rust): `WEATHER.dislikes.families.mechanical = { "rain" }`, into room as
  the other weather dislikes. The squirrel, the chickens, the yetis and the bombs get a weather voice; they
  mind diving already, so it fits.
- [x] **Bears like snow**: `WEATHER.likes.families.bear = { "snow" }`. The Spectral Bear Cub and the like have
  no weather today, and a bear cub in Winterspring snow should be happy.
- [x] **Snakes dislike snow** (cold-blooded, as reptiles already do): `WEATHER.dislikes.families.snake =
  { "snow" }`. Snakes like sand already, so they'd have both ends of the weather.
- [x] **The wolf's dislike: nap → hearth.** Wolves disliking naps reads odd (they sleep a lot); a wolf that
  would rather roam than be back at the inn fits better. It changes what's secret for wolves not yet found;
  a dislike already found stays on the card (char.dislikes keeps it), so only new finds change.
- [x] **A new trait, Skattejeger (treasure hunter)**, liking a new activity `loot`: an item of green or better
  looted (CHAT_MSG_LOOT "You receive loot"), at most a few points an hour, the per-activity cap as any like.
  Today a max-level player who doesn't gather has few likes that come on their own; loot comes in every
  dungeon. For the pets that would fit: the Røverdyr rats and the pirates' parrots as a third pick, the
  magpie-ish birds. (A trait is pinned per species, so it goes to species with a free slot only; a pin pass.)


## 5. Five obscure hidden eggs

Names and ids stay out of commit subjects and changelogs (CLAUDE.md, Releasing).

- [x] **Down from Thunder Bluff.** A big fall (air ≥ FALL_HIGH) in Thunder Bluff: "{pet} har alltid lurt på hvor
  langt det er ned fra Thunder Bluff. Nå vet den det." Fatal: its own line about the elevator.
- [x] **The answer to everything.** Exactly 42 jumps in a day, then none for 10 minutes: "{pet} har hoppet 42
  ganger i dag og føler at den har forstått noe viktig: svaret til alt." (Counted at the quiet, so 43 doesn't count.)
- [x] **Midnight at Karazhan.** In Deadwind Pass between 00:00 and 00:30: "{pet} hører noen spille piano i
  tårnet. Det er ingen der." Once ever per pet.
- [x] **A dance in the clouds.** `/dance` on a zeppelin while it's in the air (Voyage's zeppelin leg + the dance
  activity): "{pet} danser med deg høyt over skyene. Goblinen ved roret later som han ikke ser."
- [x] **Pi o'clock.** On 14 March at 15:14 or 03:14, any moment that speaks: "{pet} vil ha pai. Det er visst
  dagen for det." Rare by its window alone.


## 6. Tech upgrades

- [x] **Loyalty points in the bond entry (backup + leaderboard).** They're kept only in this client's
  SavedVariables (g.loyal), so a crash before a reload loses the session's points, and another computer never
  sees them. Send them as an extra field `lp` on the BOND entry (a protocol bump; older clients drop an unknown
  field, so nothing breaks), merged as a max like `p`, with a per-day sanity cap (`p`'s LifeCap does the same for
  the bond). On login a client takes the guild's copy when it's higher, so a crash costs at most what nobody
  heard. This is also the leaderboard's data: `Bond:LoyaltyTotal` from the guild's entries.

- [x] **A finer digest, so small losses heal.** HELLO's digest compares bond *levels* (IDEAS, known limits): points
  lost in a crash come back only if a whole level was lost. Hash each own entry's points in buckets of 25
  instead (still small on the wire), so a guildmate who heard the newer BOND sends it back on the next login.
  Cheap, and it fixes most of the "lost a crash's points" cases without new messages.

- [x] **Dev: a save point for probes.** SavedVariables are written only on logout or /reload, so a crash loses
  the debug ring and probe data (it happened twice this week). In dev mode only: once the log has gathered N
  probe or watch lines since the last save, and you're out of combat and resting, a small prompt "Probedata ikke
  lagret: /reload nå?" with a button that reloads (ReloadUI is allowed from a click). And the probes you keep
  forgetting (`/dp probe api fall` and the like) could run as passive watchers in dev mode, logging only
  their findings, so there's nothing to remember.

- [x] **Small: HELLO only on GUILD.** Version.lua handles HELLO on any channel, so a whisper can fake a "newer
  version" notice (IDEAS, suspicious). One check on the channel.
