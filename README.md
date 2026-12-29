# zxc_washme

<p align="center">
  <a href="https://shop.zxcaotic.com"><img alt="Shop: shop.zxcaotic.com" src="https://img.shields.io/badge/shop-shop.zxcaotic.com-2b2b2b?style=for-the-badge"></a>
  <a href="https://github.com/zxcaotic/zxc_washme/releases/latest"><img alt="Download the latest release" src="https://img.shields.io/github/v/release/zxcaotic/zxc_washme?style=for-the-badge&label=download&color=ab9a80"></a>
  <a href="https://discord.gg/ZMy7gmz38y"><img alt="Discord" src="https://img.shields.io/badge/discord-join-5865F2?style=for-the-badge&logo=discord&logoColor=white"></a>
</p>

![zxc Wash Me: a finger writes in the dust on a rear window](docs/washme.gif)

Dirty cars get dusty windows, all of them, and anybody can write in the dust with a finger. Everybody sees it, it drives along with the car, and it is gone when the car is washed.

Free and open: every Lua file, the page and the texts can be read and changed.

## What it does

- **Dust settles by itself.** The dirtier the car, the thicker the dust on its windscreen, its side windows and its rear window.
- **Every window counts for itself.** Two players can write on two windows of one car, and wiping one leaves the others dusty. You write where you stand: beside a door, behind the car, or leaning over the bonnet to the windscreen.
- **Write with the mouse, your character writes along.** The finger really follows your line on the glass, from close up or seen from the side.
- **Everybody sees it**, also on a moving car, and also those who come by later.
- **Gone when the car is washed.** The script looks at the dirt of the car, so nothing has to be connected to your car wash.
- **Wipe it off** with the sleeve: `/washme wipe`.
- **Hide it** just for yourself: `/washme hide`.
- **Prepared for the game's own cars.** You can write on more than 600 of them. Where the arm does not reach a window, mostly on trucks and pickups, that window only gets dusty. Your own cars work too, see below.
- **Kept in the garage.** A car that is parked and taken out again still carries its writing, for as long as it is dirty.
- **Admins** can see who wrote something and remove it.
- **23 languages**, picked from `setr ox:locale` or set in the config.
- **Nothing to install besides the folder:** no item, no SQL, no library.
- **Update notice:** the server console tells you when a newer version is out. `Config.VersionCheck = false` turns it off.

## Install

1. Download `zxc_washme.zip` from the [latest release](https://github.com/zxcaotic/zxc_washme/releases/latest) and unpack it into your `resources` folder.
2. Add this line to `server.cfg`, below ox_target or qb-target if you have one:

   ```cfg
   ensure zxc_washme
   ```

3. Restart the server.

It needs OneSync and server build 7290 or newer. If you use GitHub's green *Code* button instead, rename the folder from `zxc_washme-main` to `zxc_washme`.

## How to write

Stand at a window of a dirty car and look at it with your target key, or type `/washme`. For the windscreen, stand beside the bonnet. You reach the half of it that is on your side.

| Key | What it does |
|---|---|
| Left mouse button | hold to write |
| `Z` or right mouse button | takes back the last line |
| `V` | close up, or your character from the side |
| `Enter` or `Esc` | done |

| Command | What it does |
|---|---|
| `/washme` | write on the window in front of you |
| `/washme wipe` | wipe that window clean |
| `/washme hide` | hide all writings, only for you; once more shows them again |

## For admins

| Command | What it does |
|---|---|
| `/washmeadmin clear` | remove all writings on the nearest car |
| `/washmeadmin clearall` | remove every writing on the server, also from the server console |
| `/washmeadmin who` | who wrote on the nearest car |
| `/washmeadmin fit` | place the dust by hand on the window in front of you, for a car of your own |

Only players with the ace permission in `Config.Admin.ace` may do that. The default is what `group.admin` has in a normal `server.cfg`.

## Your own cars

Somebody can write on an added car right away: the script measures the window and picks the sheet of dust that fits its edge. If the writing floats or sinks into the glass, stand at that window and use `/washmeadmin fit`. It saves the place and prints the line for `Config.Vehicles`. From then on dust settles on that window by itself too.

## Settings

Everything is in [`config.lua`](config.lua), with a short note on every line:

| Part | What you decide there |
|---|---|
| `Config.Open`, `Config.Keys`, `Config.DrawKeys` | command, target, keys |
| `Config.Dirt` | from how much dirt dust settles and writing is possible; `Config.Dirt.dust = false` keeps the windows clean until somebody writes; `Config.Dirt.bare` keeps single windows clean, for example all but the rear one |
| `Config.Drawing`, `Config.Wipe`, `Config.Garage` | how much fits on a window, wiping, what a garage keeps |
| `Config.View`, `Config.Look` | distances, how many at once, colour and strength of the dust |
| `Config.Camera`, `Config.Sound` | camera and volume |
| `Config.Blocked`, `Config.Vehicles` | cars nobody can write on, your own cars |

## For developers

Qbox, QBCore and ESX are found on their own, and it runs without any of them. The framework is only asked for the name of a writer. That code is in [`bridge/`](bridge), with `Bridge.canUse(src)` on the server: return `false` to refuse a player.

| Export | Side | What it does |
|---|---|---|
| `exports.zxc_washme:clear(netId, window)` | server | removes the writings, for a wash script that leaves the dirt as it is. Without a window: on the whole car |
| `exports.zxc_washme:has(netId, window)` | server | is something written on this car, or on this window |
| `exports.zxc_washme:hasWriting(vehicle, window)` | client | the same on the client |
| `exports.zxc_washme:isWriting()` | client | is this player writing right now |

Windows have the numbers of the game: 0 left front, 1 right front, 2 left rear, 3 right rear, 4 and 5 between them, 6 windscreen, 7 rear.

## From 1.0 to 2.0

Replace the folder and restart the server: the new models have to be loaded. Your `config.lua` from 1.0 keeps working, and so do the places saved with `/washmeadmin fit`; both count for the rear window. If you only want the rear window dusty as before, set `Config.Dirt.bare = { 0, 1, 2, 3, 4, 5, 6 }`.

## What has been tried

Version 1.0 has been tried in the game on Qbox, with one player. What is new in 2.0 (the windscreen and the side windows), a second player, QBCore, ESX and running without a framework have been checked with a simulated game, servers and players, not yet in the game. If something is wrong there, please open an issue or tell us on Discord.

## Licence

You may use and change it on any server, also on one that earns money, and share it for free with the credit left in. You may not sell it or put it into something you sell. The full text is in [LICENSE](LICENSE). The font Patrick Hand is under the SIL Open Font License, see `web/fonts/LICENSES.txt`.

## More from zxcaotic

This one is free, and so is [zxc_roundabout](https://github.com/zxcaotic/zxc_roundabout), a playground ride for you and your friends. If you like how they are made, have a look at our other scripts for Qbox, QBCore, ESX and standalone servers at **[shop.zxcaotic.com](https://shop.zxcaotic.com)**.

| [![zxc Sketchbook](docs/shop-sketchbook.webp)](https://shop.zxcaotic.com/package/zxc-sketchbook/) | [![zxc Skate](docs/shop-skate.webp)](https://shop.zxcaotic.com/package/zxc-skate/) | [![zxc Paper Plane](docs/shop-paperplane.webp)](https://shop.zxcaotic.com/package/zxc-paperplane/) |
|:---:|:---:|:---:|
| **[zxc Sketchbook](https://shop.zxcaotic.com/package/zxc-sketchbook/)**<br>A sketchbook your character really holds | **[zxc Skate](https://shop.zxcaotic.com/package/zxc-skate/)**<br>Real flips, grabs and grinds on the map you already have | **[zxc Paper Plane](https://shop.zxcaotic.com/package/zxc-paperplane/)**<br>Write a note, fold it, throw it. Somebody will find it |

Help, ideas and news: [Discord](https://discord.gg/ZMy7gmz38y)
