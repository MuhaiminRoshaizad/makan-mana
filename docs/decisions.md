# Architecture decision records

Each record states the context, the decision and its consequences. Records
are numbered in the order they were made and are never renumbered, since code
comments cite them (`docs/decisions.md 017`). A record that no longer holds
is marked superseded rather than deleted.

| No. | Decision | Status |
|-----|----------|--------|
| 001 | No account, no login | Accepted |
| 002 | One phone, no groups or voting | Accepted |
| 003 | Live location, with a dropped pin as the fallback | Accepted |
| 004 | Search radius set on the map, up to 50 km | Superseded by 019 |
| 005 | English only | Accepted |
| 006 | Light mode only | Accepted |
| 007 | Places from Google Places API, with a key per platform | Superseded by 017 |
| 008 | Ask Google only for the fields shown | Superseded by 017 |
| 009 | iOS style on both platforms | Accepted |
| 010 | Two tabs in a floating bar | Accepted |
| 011 | Messages as a toast from the top | Accepted |
| 012 | Back on the Spin tab must be pressed twice | Accepted |
| 013 | Colour lives in the wheel | Accepted, wheel shape amended by 021 |
| 014 | The spin is simulated, not scripted | Accepted |
| 015 | Keep the name Makan Mana | Accepted |
| 016 | Portrait and landscape | Accepted |
| 017 | Places from a list bundled into the app | Accepted |
| 018 | MapLibre with OpenFreeMap tiles | Accepted |
| 019 | The wheel starts empty, and filters are kept | Accepted |
| 020 | Slot-machine icon and opening | Accepted |
| 021 | The wheel rises from behind the tab bar | Accepted |
| 022 | One place card for the wheel and the map | Accepted, heights amended by 025 |
| 023 | Place names are tidied for display | Accepted |
| 024 | Every sheet is dragged as a whole | Accepted |
| 025 | The place card has three heights; a winner is framed with you | Accepted |
| 026 | Problem states sit above the grey wheel | Accepted |

## 001: No account, no login

### Context

The app answers one question for one person at lunchtime. It stores nothing
about anyone.

### Decision

No sign-up, no login and no server of its own.

### Consequences

Nothing to host and no auth code to maintain. Settings live on one phone and
do not follow the user to another.

## 002: One phone, no groups or voting

### Context

The office decides out loud at the table. Voting in the app would need
accounts (001), a server and notifications.

### Decision

One person spins on one phone. No groups, invites or votes.

### Consequences

Others see the result on that phone or when the place is sent to them.

## 003: Live location, with a dropped pin as the fallback

### Context

Lunch is not always at the office. App Store Review Guideline 5.1.1(iv)
asks for a way to use the app without sharing location.

### Decision

Search starts from the phone's live location, asked for the first time the
user searches and used only while the app is open. If location is refused or
off, the user drops a pin on the map. There is no saved home pin.

The location is read again each time the app returns to the front and when
You is tapped, since Android keeps the app's process alive in the
background and a single reading went stale after the phone moved. It is not
tracked while the app is open, and a spin holds any new reading until its
card closes, so the wheel never changes under a spin. Moves under 100 m are
ignored as GPS wander, and no reading older than 10 minutes is used. While
it checks, the Spin tab says so on the count line; after a real move, a
toast says the places were updated. On the map, You has the crosshair icon
and doubles as the locate button: it brings the map back to you as well as
searching round you. You and Pin are 48 dp circles under the 3D circle, the
one in use dark.

The pin stays at the centre of the map and the map moves under it. It lifts
while a finger is on the map, and the spot under its tip once the map stops
is the search centre. Dragging the pin itself was rejected because the
finger covered the spot being aimed at.

### Consequences

The one permission prompt appears when its purpose is obvious. A user without
location drops the pin again each session.

## 004: Search radius set on the map, up to 50 km

Superseded by 019: distance is now a filter from 500 m to 15 km, and the map
draws it as a ring.

### Context

A radius in kilometres means little until you see the area it covers. Google
Nearby Search accepts up to 50 km.

### Decision

The radius was set on the map and drawn as a circle, up to 50 km.

## 005: English only

### Context

The app is for one office, where English is enough.

### Decision

Plain English strings with no localisation layer.

### Consequences

Adding localisation later is mechanical work; carrying an unused layer now
has a cost on every string.

## 006: Light mode only

### Context

The app is opened for a minute at lunchtime, in daylight.

### Decision

One light theme. No dark mode.

### Consequences

Every colour is decided once. The app stays light when the phone is dark.

## 007: Places from Google Places API, with a key per platform

Superseded by 017. Applies again if a live Google source returns.

### Context

A server only to hide an API key would need hosting for an app with no other
server work.

### Decision

The app called Places API (New) directly, with one key per platform,
restricted to that app and capped by a daily quota in Google Cloud. The key
was never committed.

### Consequences

A key shipped in an app can be extracted, so the restriction and the
quota are what limit misuse. Whether Places API (New) honours an
app restriction on its REST endpoint was never tested.

## 008: Ask Google only for the fields shown

Superseded by 017. Applies again if a live Google source returns.

### Context

Places bills a request at the tier of its most expensive field. Rating and
review count are Enterprise fields; reviews add Atmosphere. Google's terms
allow caching place IDs only.

### Decision

Every request carried a field mask of the fields on screen. Only place IDs
were kept between sessions.

### Consequences

Every search was a fresh request needing the internet, and places had to be
shown on a Google map with Google's attribution.

## 009: iOS style on both platforms

### Context

Building and testing two designs doubles the UI work for one developer.

### Decision

One look on Android and iOS, following iOS: presses dim instead of rippling,
pages slide in from the side, the back control is a chevron, and icons come
from `CupertinoIcons`.

### Consequences

Android users do not get Material ripples and page motion. A conventions
test rejects Material icons.

## 010: Two tabs in a floating bar

### Context

Spin and Map show the same places and are switched between many times a
session.

### Decision

Two tabs, Spin and Map, in a capsule bar floating over the content. Switching
tabs is instant; only pages and sheets animate in.

### Consequences

Scrolling pages leave room under their last row for the bar. Sheets opened
from a tab open on the root navigator, or the bar covers them.

## 011: Messages as a toast from the top

### Context

A message at the bottom would cover the tab bar or the Spin button.

### Decision

Short messages drop in as a toast from the top, above every page and sheet.
`SnackBar` is not used.

### Consequences

A conventions test rejects `SnackBar`.

## 012: Back on the Spin tab must be pressed twice

### Context

A stray back swipe should not close the app mid-decision, and a confirm
dialog is heavier than the risk.

### Decision

Back on Map goes to Spin. Back on Spin shows "Press back again to close
Makan Mana" for 2 seconds; a second Back in that time closes the app.

### Consequences

On Android 14 and later the app claims every Back (`HandleEveryBack`) so the
system cannot close it first, which gives up the predictive back-to-home
preview.

## 013: Colour lives in the wheel

### Context

Well-rated wheel apps such as Tiny Decisions and Spin The Wheel put colour
in the wheel and keep the rest of the screen plain. A single accent colour
was tried in yellow and in green and rejected.

### Decision

The wedges cycle through seven colours: tomato, orange, mustard, leaf green,
sky, blue and berry. Each label is white or ink, whichever passes WCAG AA on
its wedge. Everything else is ink on soft white. Each place's map pin takes
its wedge's colour.

### Consequences

The rest of the app cannot use colour for meaning; state is shown by weight,
shape and words.

## 014: The spin is simulated, not scripted

### Context

A wheel that picks a result and animates to it can feel rigged, and
near-misses look staged.

### Decision

The wheel runs on a physics model in `wheel_physics.dart`. A peg sits
between every two wedges. The arrow is a flapper that resists each peg like a
spring over the last part of a wedge, and the wheel slows under constant
friction. It starts each session at a random angle.

| Parameter         | Value              | Meaning |
|-------------------|--------------------|---------|
| Friction          | 2.0 segments/s²    | Steady slowdown |
| Flapper reach     | 0.35 of a segment  | How far before a peg the flapper starts to resist |
| Flapper stiffness | 10                 | Spring constant |
| Top speed         | 18 segments/s      | A harder throw is capped here |
| Throw threshold   | 3 segments/s       | A slower release coasts instead of spinning |

These values are for 14 places or fewer. Above 14, friction, stiffness, top
speed, the Spin button's speeds and the throw threshold are multiplied by
places / 14, so every size turns about 2.2 times in about 5 seconds and rolls
back on about a quarter of spins. Unscaled, 40 places turned 0.8 times.
Smaller wheels are not slowed, since their pegs would stop them within a turn
or two.

### Consequences

A slow wheel is pushed back by the flapper, so near-misses happen on their
own. Since 028 the place is picked by its odds first, and the throw is made
just strong enough to land there; the wheel still gets there on the same
physics. Simulations show no bias at 14, 20, 40, 100 and 300 places (chi-square
under the 5% critical value; at 14 places, 16.0 against 22.4). A spin takes
4 to 6 seconds. Tests drive the model with fixed throws, not gestures.

## 015: Keep the name Makan Mana

### Context

It is the question the app answers, in the office's own words. The name is
widely used: Maybank's MAE app has a "Wheel of Makan Mana", and
makanmana.app and wemakanmana.com are food pickers.

### Decision

The app stays Makan Mana, with the id `my.minned.makanmana`.

### Consequences

Apple requires a unique store name, so a store release would need a
different listing name.

## 016: Portrait and landscape

### Context

A phone may sit on its side in a stand or a car mount.

### Decision

Every screen works in both orientations. In landscape the Spin tab puts the
place's name on the left and the wheel on the right half.

### Consequences

Every screen is laid out and tested twice, including with large text. A
landscape phone is about 400 dp tall, so the wheel is smaller there.

## 017: Places from a list bundled into the app

### Context

Places API needs a Cloud billing account, and with a debit card Google asks
for an RM120 deposit before any use. A list prepared offline costs nothing
and still carries ratings and review counts for the filters.

### Decision

Places come from a list prepared about monthly on the developer's computer,
kept out of the repository and bundled at build time. Every screen reads
places through `PlacesRepository`, and a build flag picks the source
(`MAKAN_MANA_PLACES`, or `MAKAN_MANA_DEMO=true` for made-up places), so a live
source can replace the list without touching a screen. See
[Infrastructure](infrastructure.md).

### Consequences

Places exist only within 15 km of the list's centre. Ratings can be a month
old, hours and reviews up to three months. Each place has at most five
reviews, in Google's "most relevant" order, which is what Google shows a
visitor who is not signed in. Places without hours count as unknown, are left
out by Open now, and show "Hours not known". A new list needs a new build,
and builds made elsewhere, such as on CI, have no places.

## 018: MapLibre with OpenFreeMap tiles

### Context

The Google Maps SDK needs the same billing account as Places (017).
OpenFreeMap needs no key or account, and MapLibre draws its vector tiles,
3D buildings included, on Android, iOS and the web.

### Decision

The Map tab uses `maplibre_gl` with OpenFreeMap's Liberty style, tilted to
show buildings in 3D. Pins are the places on the wheel in their wedge
colours, inside a ring for the Distance filter. Liberty's own restaurant
icons are hidden so they do not compete with the pins.

The map shows no OpenStreetMap credit. ODbL 4.3 requires one only for public
use, meaning use by anyone other than the map's owner, and this app is used
by its owner alone.

### Consequences

OpenFreeMap is one person's project on donations with no SLA; if it stops,
the style URL moves to another vector tile host. 3D buildings appear only
from zoom 14. Android builds need JDK 21 and iOS needs 15.5 or later. If
anyone else uses the app, the OpenStreetMap credit must come back.

## 019: The wheel starts empty, and filters are kept

### Context

Defaults applied silently meant the first wheel was not what the person
wanted. Asking every lunch would be worse.

### Decision

On first launch the wheel is blank and asks what the person is after. The
filters hold distance (500 m to 15 km), kind of place, minimum rating,
minimum reviews, open now and how many places go on the wheel (5, 10, 20 or
all, nearest first). Once chosen they are saved with `shared_preferences`
and applied on every later launch. The app always loads every place within
15 km; Distance narrows that in memory, so match counts are right at any
distance without searching again.

### Consequences

The first lunch takes one more step. Holding every place within 15 km is
cheap for the bundled list; a live source that pages 20 results at a time
would need another way to count matches.

## 020: Slot-machine icon and opening

### Context

The app needed an icon and a launch that say "spin for food".

### Decision

The icon is three reels in a white frame on the app's ink, stopped on a
bowl, a burger and a cup in the wheel's colours, with a pointer above and two
gold sparks. On launch the reels roll and stop one after another, the sparks
flash, and the screen rolls away like the next reel while the app rolls up
from below.

The drawing exists once, in `lib/app/opening/reels_art.dart`. A test writes
Android's adaptive and themed icons, the system splash and every PNG icon
from it (`--dart-define=UPDATE_ICONS=true`), and otherwise fails if a
committed file has drifted. Android 12 and later show the rolling reels on
the system splash, earlier versions on the launch background, and Flutter's
first frame draws the same frame so there is no jump. iOS shows a plain ink
launch screen, as Apple asks, and the reels fade in. Reduce Motion shows them
stopped and fades the opening.

### Consequences

Every cold start spends about 1.8 s from the first frame to the app.

## 021: The wheel rises from behind the tab bar

### Context

A full wheel had to fit the screen's width, so wedges were short and long
names were cut.

### Decision

The wheel is a large circle, 720 dp across on a 412 dp phone, whose top
meets the arrow 43% of the way down the screen; only its top shows, running
on behind the tab bar. The Spin button floats above the bar. Above the arrow,
the place count and the rating and distance of the place under the arrow sit
on fixed lines, and the name between them has three lines' room, shrinking
from 36 to 22 rather than moving either line. Wedge names read from the rim
inwards at one size and wrap onto two lines; only a longer name shrinks,
then takes a third line, then ends in an ellipsis. In landscape the wheel
takes the right half.

### Consequences

Each name gets the length of the screen's lower half, and the readout
changes as the wheel turns without anything jumping. Only three or four
wedges show at once. Keyword-stuffed listings (the longest is 114
characters) still end in an ellipsis on the wedge, though not above the
arrow up to about 150 characters.

## 022: One place card for the wheel and the map

### Context

The wheel showed a full sheet and the map a smaller card with different
figures and no reviews, so the two tabs read as two apps. Pins jumped to
their chosen size with no motion.

### Decision

A place shows the same way wherever it comes from: after a spin, and on a
tapped pin, a card rises over the tab (heights in 025). Pulled up fully it
becomes a sheet with the reviews and the tab bar slides away under it.
Tapping another pin changes the place on the open card. The wheel's card has
See on map, which opens the Map tab with every other place hidden, flies to
the winner and shows its card; Show all, or closing the card, brings the
others back. A spin on the map ends the same way.

The map opens framed on the listed places and you, clear of the controls
over it, and reframes when the filters change the list. Pins move on the
app's spring (`AppMotion.spring`): a chosen pin springs up and settles, as
does each pin a map spin hops across. Pins carry no names, which turned busy
areas into walls of text; only a spin's winner shows its name, while it is
alone on the map.

### Consequences

The card lives inside its tab, not on a route, so Back reaches it through
`TabBack`, stepping the card down before the tab's own Back rules apply.

A pin springing or settling is drawn by Flutter over the map and handed back
to MapLibre once still. Animating it inside MapLibre with a GeoJSON update
per frame moved in steps up to 290 ms apart on a Pixel 9 Pro. Flutter's pin
cannot follow a moving camera, so whenever the camera moves the pin returns
to the map in its final pose.

Double-tap zoom is off, because MapLibre holds every single tap until it is
sure no second tap is coming. Pinch still zooms.

## 023: Place names are tidied for display

### Context

In the list, 471 names were in capitals, 348 carried a town the card already
gives as a distance, and 204 of the places passing the default filters ran
past 30 characters, crowding the wheel and the card.

### Decision

The app shows each place under a name tidied by `cleanName` in
`place_name.dart`, keeping Google's own name for the Maps link and the kind
rules. Shouted or all-lowercase names get title case. A place or branch after
a separator or in brackets is removed ("Baeshake Cafe | Bertam, Penang"
becomes "Baeshake Cafe"), as are menu notes, company suffixes, registration
numbers and emoji. A name in two scripts shows its Latin part as the heading
and the Chinese, Thai or Tamil part beneath in smaller grey type. A name with
no Latin letters is shown as it is. Spelling is left as the owner wrote it.

### Consequences

The rules are heuristics. A place word mid-name with no separator ("Kopi
Saigon Pokok Sena Penang") stays, and mixed-case names are never touched, so
"GDGN Vintage Cuisine SUNWAY CARNIVAL MALL" keeps its capitals. Notes such as
"Halal certified" are dropped from the displayed name.

## 024: Every sheet is dragged as a whole

### Context

Inside Flutter's `showModalBottomSheet`, pulling the content moved only the
content, so the Filters sheet looked like it was stretching, and only the
handle dragged the sheet.

### Decision

`showAppSheet` draws its own sheet and backdrop. A pull from the handle, or
from content scrolled to its top, moves the whole sheet with the finger and
lightens the backdrop. A quarter of the sheet's height or a downward flick
closes it at the flick's speed; less springs it back. A sheet is as tall as
its content, at most just below the status bar when scroll controlled
(Filters), and never taller than the place card at full height.

### Consequences

The app owns its sheet's drag and inset handling. A conventions test rejects
`showModalBottomSheet` outside `showAppSheet`.

## 025: The place card has three heights; a winner is framed with you

### Context

The card took half the wheel with buttons most spins do not need, the
Google Maps credit showed through the card's foot, and a place with no
reviews grew into a blank sheet. Flying the map in on a winner alone hid how
far away it was.

### Decision

The card opens small, with who won, the name and three figures (rating,
reviews, distance). A tap or pull up takes it to medium, adding the hours,
Open Google Maps and See on map side by side, and Spin again beneath. A map
card has no See on map, so its Spin again sits beside Open Google Maps. Another
tap takes it to the full sheet with the reviews. A pull down or Back steps down a
height, and below small the card closes. A place with no reviews stops at
medium. The reviews and the Google Maps credit fade in only at full height.

On the map, a spin's winner, or a place sent from the wheel, is framed
together with you or the dropped pin, clear of the top strip and the small
card. With neither, the camera flies in on the winner alone.

### Consequences

`PlaceCardHost` measures all three heights and runs one unbounded animation
controller across them. The framing allows a fixed 200 dp for the small card,
so at very large text sizes the card may cover the blue dot.

## 026: Problem states sit above the grey wheel

### Context

When the Spin tab had no wheel to show (location off or not allowed, no
position, nothing passing the filters, a failed search), it showed a column
of text alone in an empty screen. The screen shown before the filters are
first chosen already had a better shape: the message above the arrow and a
grey wheel waiting below.

### Decision

Every Spin tab state without a wheel uses that first-run layout, through
one `StatusMessage`: a title, one line saying what to do, one filled button
for the fix, and any other way out as plain text under it. "Choose a spot on
the map" became "Drop a pin instead", matching the map's Pin control. On its
side the text starts at the left, beside the wheel.

### Consequences

The tab never looks empty, and the grey wheel sits where the real one will
appear. `StatusMessage` text is a little smaller everywhere, the map's
messages included, so it fits the room above the arrow at large text sizes.

## 027: A card from the wheel leads back to it

### Context

On a card sent from the wheel with See on map, Spin again hopped across the
map's pins, and nothing on the card led back to the wheel the spin came
from. Back took up to three presses to get there.

### Decision

On a card sent from the wheel, Spin again returns to the Spin tab and spins
the wheel, and one Back returns to the wheel as it landed. Either way every
place comes back on the map. On a card from a spin made on the map, Spin
again still spins on the map, and a tapped pin's card has no Spin again.

### Consequences

`backToWheelProvider` is the way back, as `aloneOnMapProvider` is the way
there: the shell opens the Spin tab and the Spin tab spins.

## 028: Each place has its own odds

### Context

Every place had the same chance, and nothing anyone did changed it. A run
of spins at lunch could land on the same place again and again.

### Decision

Each place has a weight that starts at 1, and its chance is its weight over
the total. The wedges stay the same size and the odds are not shown. A spin
picks the place first, then searches for a throw within the Spin button's
range that lands there on the wheel's own physics. A flick keeps its
strength to within 15%, stretched up to two and a half times for a gentle
flick that cannot reach the place otherwise. The map's spin picks its
winner the same way; its hops are for show.

Each win halves a place's weight until midnight, so a half, a quarter, then
an eighth. Games use the same idea so luck does not come in streaks, as
Dota 2's pseudo-random distribution lowers a chance after it fires, and
Spotify's Fewer Repeats shuffle does the same for songs.

A heart beside Close on every place's card makes it a favourite, which
doubles its weight until the heart comes off. The heart is ink like
everything else (013), outlined or filled. The filters sheet has a Favourites only
switch, with the hearted places listed under it and a heart on each to
take it off. A heart taken off there stays in the list until the sheet
closes, so a slip can be undone. Reset odds at the foot of the sheet asks first,
then forgets wins, skips, lunches and ratings. Hearts and notes stay,
since people said those rather than the wheel learning them.

Skip takes the place of Spin again on a winner's card (025, 027). It
lowers the place's weight by 30%, an effect that halves each week, and
spins again without it. It is a small cut because "not today" says little
about the place. No weight goes below 0.2 or above 4
before today's wins are counted, so no place drops out and none takes over.

Opening Google Maps does not show that anyone went, so lunch is said with
one tap. A winner's card has Skip and We're going side by side, and any
other place's card has We're eating here. One place a day counts: marking
a second one reads Eat here instead, names the first, and lets the first go
as if it had never been chosen. Tapping Going again takes the mark back.
Open Google Maps and See on map share the row below. Lunch at a place cuts
its weight to a third that day, climbing back to full over a week, since
people want something else right after a meal and want it again as days
pass (Kapoor, Subbian, Srivastava and Schrater, "Just in Time
Recommendations: Modeling the Dynamics of Boredom in Activity Streams",
WSDM 2015). It can still win any day.

Once lunch was had at a place, its card asks "Been here?" with Good and
Not great, and keeps a note for next time. Good raises the weight by 30%
and Not great halves it. Not great moves it further than a skip, since a
rating says more than a pass does (Hu, Koren and Volinsky, "Collaborative
Filtering for Implicit Feedback Datasets", ICDM 2008). Only the latest
answer counts, and tapping it again takes it back. A lunch from an
earlier day that nobody rated is asked about once, the next time the app
opens, after the opening and once the places have loaded. The sheet
offers Good, Not great and We didn't go, and the last lets the visit go.

Two hours after lunch is marked, a local notification asks "How was X?",
and tapping it opens the same question. There is only ever one reminder:
marking another place moves it, and taking the lunch back cancels it.
The first time anyone marks lunch, the app says what the reminder is for
before the phone asks for permission. Saying no there
means no reminder and no second ask, and the question on the next open
still covers it. The timing is loose (Android's inexact alarm), so no
exact-alarm permission is needed. flutter_local_notifications is held at
22.x, since 23 needs Android Gradle Plugin 9.1 and compileSdk 37, ahead
of what Flutter uses here.

### Consequences

`oddsProvider` holds what the app remembers about each place, by Google
place id, and `PrefsOddsStore` keeps it on the phone. Nothing leaves it.
Wins from earlier days, and skips over two months old, are dropped when
the app starts.


## 029: One card on both tabs, with one main button

### Context

A winner's card had four buttons on the Spin tab and three on the Map
tab, and any other place's card had two. The card left out whichever
buttons its tab gave no action for: the Map tab has no See on map, since
the map is already showing, and only a winner can be skipped. The same
place looked different depending on where it was opened, and four
buttons of equal weight left no obvious first choice.

### Decision

The card is the same on both tabs. One full-width button says where lunch
is: We're going on a winner's card, We're eating here on any other. Under
it sit two quiet text buttons, Open Google Maps and, on a winner's card,
Spin again. Spin again is what Skip was (028): it lowers the place's odds
a little and spins again without it. Once lunch is marked, Spin again
fades where it stands, so nothing else on the card moves.

The distance figure takes over from See on map. It carries a chevron, and
a tap shows the place on the map: the Spin tab switches to the map, and on
the Map tab the camera flies in on the place while the card drops to its
smallest height. The card keeps its three heights (025), and the wheel's
wedges stay the same size (028).

The odds are shown, where 028 kept them hidden. A round chart button at the
Spin tab's top right, opposite Filters, opens Today's odds: the places on
the wheel in three groups, better odds, even odds and lower odds. A place
in the first or last group shows its chance as 1 in N, and under its name
what moved it, such as Favourite, Good, Lunch here 2 days ago, Skipped
today or Won today, each with an arrow up or down. The even places share
one chance, given once in their group's heading, and fold away after
four, since on most days nearly every place is even. A skip is named for
two weeks, after which it lowers the odds by under a tenth. Each row has a
square in its wedge's colour, to find it on the wheel. The rows have no
lines between them.

Reset odds moves from the foot of the filters sheet (028) to the foot of
this list, where the odds it clears are on screen. It still asks first.

The card shows the place's chance on the row with its hours, at the right
end, as "1 in 24 today", and a tap opens the list on that place. A win
halves the odds at once, so a winner's card says the chance it won at,
"Won at 1 in 12". A place that is not on the wheel shows no chance. With
large text the chance wraps below the hours.

### Consequences

`PlaceActions` no longer takes a See on map action; `PlaceSummary` does,
for the distance. `reasonsFor` in the odds domain turns a place's record
into the chips.
