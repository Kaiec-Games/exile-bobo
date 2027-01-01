# itch.io page: kaiec.itch.io/exile-dodo

Files are uploaded with `./itch.sh`, see `AGENTS.md`. Everything below is set by hand on the website.

## Settings
- Title: Exile Dodo
- Short description: Be the last dodo on a sinking island. Guard your egg.
- Classification: Games. Kind of project: HTML. Pricing: $0 or donate
- Upload `html5`: "This file will be played in the browser". Others: tick their system
- Embed: 1280 x 720, fullscreen button on, mobile friendly on (orientation default, which means landscape for this size), SharedArrayBuffer off
- Genre: Action. Tags: third-person-shooter, singleplayer, multiplayer, 3d, low-poly, birds
- Generative AI: yes, for graphics, sound, text and code
- Visibility: public since 1 January 2027

## Theme
Background #0d1830, panel #17264a, text #fff6e0, links #ffc95c, buttons #ff6b57. Banner `banner.png`, cover `cover.png`, behind the start button `embed.jpg`, screenshots `../page/shot1.jpg` to `shot6.jpg`, shown in the sidebar ("Auto" hides them).

Custom CSS, puts the call for testers (the first quote of the description) above the banner on computers. Without testers wanted, take out the quote and the CSS:
```css
.inner_column { position: relative; }
.formatted_description blockquote:first-child { border: 0; background: #ff6b57; color: #2a0f0a; border-radius: 10px; padding: 14px 20px; margin: 0 0 20px; font-style: normal; }
.formatted_description blockquote:first-child h2 { color: #2a0f0a; margin: 0 0 6px; }
.formatted_description blockquote:first-child p { margin: 0 0 6px; }
.formatted_description blockquote:first-child a { color: #2a0f0a; text-decoration: underline; }
@media (min-width: 1000px) {
.inner_column { padding-top: 200px; }
.formatted_description blockquote:first-child { position: absolute; top: 12px; left: 50%; width: 900px; margin: 0 0 0 -470px; box-sizing: content-box; }
}
```

## Description

> ## 📣 Testers wanted! / Tester gesucht!
> **Help us bring Exile Dodo and more apps and games to the Play Store.** Google asks for at least 12 testers for 14 days. All you need is an Android phone. [**Become a tester**](https://kaiec-games.github.io/tests/#en)
>
> **Hilf uns, Exile Dodo und weitere Apps und Spiele in den Play Store zu bringen.** Google verlangt mindestens 12 Tester für 14 Tage. Du brauchst nur ein Android-Handy. [**Tester werden**](https://kaiec-games.github.io/tests/)

Website: [kaiec-games.github.io/exile-dodo](https://kaiec-games.github.io/exile-dodo/)

---

**Eight armed dodos on an island that slowly sinks into the sea.** Collect weapons and timber, build your way up and be the last one left.

Every dodo has one egg. Knocked out, you hatch from it as a chick and play on. Without an egg you are extinct. So hide yours well, or carry off the eggs of others. Carrying an egg makes you slower, and you can neither shoot nor build.

- Alone against the computer, or with up to eight devices in the same local network, or with a code over the internet, in the browser and in the installed versions together
- Seven maps: island, labyrinth, town, fortress, gorge, atoll and building yard, or a random one
- The sea rises in steps, without a break or not at all, and you set how long it takes
- Practice island that shows every move
- Mouse and keyboard, controller or touch; every key and button can be changed
- Runs on ordinary computers, with a low graphics level for older laptops
- English and German
- No ads, no account, no tracking

### Controls
| | |
|---|---|
| WASD, mouse, Space | walk, look, jump |
| Shift, C | run, duck |
| Left / right mouse button | fire / aim |
| Q, E, F | build sail (wall), gangway (ramp), raft (floor) |
| G | egg: lay, pick up, put down |
| 1-5 or mouse wheel, R | weapon, reload |
| Esc, F11 | pause, full screen |

### Good to know
- **macOS:** the app is not notarized by Apple, so the first start is blocked. Allow it under System Settings > Privacy & Security.
- **Local network:** all devices need the same version.

### Use of AI
Generative AI was used to assist in creating the code and assets.

---

## Auf Deutsch

**Acht bewaffnete Dodos auf einer Insel, die langsam im Meer versinkt.** Sammle Waffen und Holz, baue dich nach oben und bleib als Letzter übrig.

Jeder Dodo hat ein Ei. Wirst du besiegt, schlüpfst du daraus als Küken und spielst weiter. Ohne Ei bist du ausgestorben. Versteck deins also gut, oder trag die Eier der anderen davon. Wer ein Ei trägt, ist langsamer und kann weder schießen noch bauen.

- Allein gegen den Computer oder mit bis zu acht Geräten im selben lokalen Netzwerk, oder mit einem Code übers Internet, im Browser und in den installierten Fassungen zusammen
- Sieben Karten: Insel, Labyrinth, Stadt, Festung, Schlucht, Atoll und Bauplatz, oder eine zufällige
- Die Flut steigt in Schritten, ohne Pause oder gar nicht, und du stellst ein, wie lange es dauert
- Übungsinsel, die alles zeigt
- Maus und Tastatur, Controller oder Touch, alle Tasten änderbar
- Läuft auf gewöhnlichen Computern, mit niedriger Grafikstufe für ältere Laptops
- Deutsch und Englisch
- Keine Werbung, kein Konto, kein Tracking

**macOS:** Die App ist nicht von Apple beglaubigt, der erste Start wird deshalb blockiert. Freigeben unter Systemeinstellungen > Datenschutz & Sicherheit.

**Einsatz von KI:** Bei der Erstellung von Code und Assets wurde generative KI zur Unterstützung eingesetzt.
