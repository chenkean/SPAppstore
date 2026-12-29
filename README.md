# SPAppstore

> [!NOTE]
> Switch language: [English](README.md) · [中文](README-CN.md)

> [!NOTE]
> Yes, this is almost entirely written by an LLM. Do with that what you will.

An app store for Volvo SPA Sensus head units. It shows up in the car as **Homebrew**. Add community
repositories, then install, update and remove apps from the centre display.

> [!CAUTION]
> **Installing unofficial software can permanently damage your car's head unit.** This software is provided as is, with no warranty. You use it entirely at your own risk, and the authors accept no responsibility for any damage. **IHU 3.0, 3.1 and 3.2 are all fully supported.**
>
> **IHU 3.0 and 3.1: never install 1.1.3 or anything older.** Those old versions can make the unit restart again and again. Use the [latest release](../../releases/latest).
>
> **Does your unit keep restarting?** See [A unit that keeps restarting](docs/car-install.md#a-unit-that-keeps-restarting).
>
> Apps have full access to the head unit. Only add repositories from people you trust.

> [!IMPORTANT]
> **This project is not affiliated with Volvo in any way**, and **no Volvo VBF files or firmware are included or will be provided.** The VBF on the Releases page contains only this app.

## Install

You need a USB stick formatted as **FAT32**.

1. Download `Homebrew_v<version>.vbf` from the [latest release](../../releases/latest). The one that ends in `_update.vbf` is
   for cars that have Homebrew already.
2. Copy it to the **root** of the USB stick, not into a folder. Remove any other `.vbf` files from the stick.
3. Plug the stick into the car.
4. The car offers a **Gracenote** update. That is this app: install it.
5. When it has finished installing, leave the USB stick in, lock the car and leave it for **4-5 minutes**.
6. Unlock the car and turn it back on. Check that **Homebrew** is among your apps.
7. Once you see it there, you can take out the USB stick.

After that, Homebrew can install `.vbf` files from a USB stick by itself, its own updates included, in seconds and without
the steps above: open **Repositories** and press **Install from USB**. The version it replaces is kept, so you can go back.

To find apps, open **Repositories** and press **Discover**: it lists public repositories on GitHub, each with an **Add** button. Touch a repository to see which apps are in it.
[How to keep yours off that list](docs/repositories.md#being-found-or-not).

**Add repositories automatically**, on the same tab and in the settings, adds everything Discover finds, whenever Homebrew is opened. It is off
as shipped, and installs nothing. A repository you remove is not added again.

On the **Apps** tab, tap every app you want: they are downloaded and installed one after the other, and each shows how far it is.
When two or more apps have a newer version, **Update all** on the **Apps** and **Installed** tabs updates them one after the other. You can
go on using Homebrew meanwhile.

**Update in the background** in the settings does that by itself when the car starts, for Homebrew too. It is off as shipped, begins with a
test run, and switches itself off if anything crashes. [How it works](docs/background.md)

**Notifications** in the settings has the car tell you about updates, new apps and new repositories, and about each app that is installed or updated. They
are on as shipped, and each kind has its own switch. For new repositories Discover searches once a day; switch *New repositories* off to
stop that. [How it works](docs/technical.md#repositories)

If the car says *"a newer version is installed"*, see [Installing onto a real head unit](docs/car-install.md).

## Chinese screen

The whole of Homebrew is in **Chinese** as shipped: every label, button, notice and dialog. Switch to English at any time under **Settings → Language**; the choice is remembered, and the service is told about it, so the repositories you add are read in the order below. This README is in Chinese too: [README-CN.md](README-CN.md).

How it works: every string on the screen is written in English in the QML files, and wrapped in `I18n.tr("English", store.lang)`. The Chinese words live in [qml/i18n.js](qml/i18n.js): one dictionary (`ZH`) that maps each English string to its Chinese one. A string missing from the dictionary falls back to English, so nothing is ever left untranslated by accident.

To improve the Chinese, or to add another language, edit that dictionary: the key is the English string exactly as it appears in the QML, the value is what the screen says. Run `python tools/preview.py` to see the screen without a car.

## GitCode repositories

Homebrew reads repositories on **GitCode** as well as on GitHub, so a repository does not have to be on GitHub to be added.

Which host is tried first follows the language of the screen:

| Screen language | `user/repo` is read from | then |
|---|---|---|
| Chinese (default) | GitCode | GitHub |
| English | GitHub | GitCode |

When the first host has no index there, or cannot be reached at all, the same repository is tried on the other host, and the address Homebrew keeps becomes the one that worked. A GitCode address is read through its API v5 `raw` endpoint, which serves packages too.

Every other address form works on both hosts: `gitcode.com/user/repo`, `user/repo@branch`, `gitcode.com/user/repo/tree/branch/folder`, and full `https://` addresses. [Making and adding repositories](docs/repositories.md) lists them all.

## Build it yourself

You need Python 3.9 or newer, Git and an internet connection for the first build.

```sh
pip install ziglang
python build.py car <XX>
```

Replace `<XX>` with two capital letters, such as `BC`. They must be higher than any you have installed
before, or the car refuses the file.

The finished VBF is in `build/car/`. Install it with the steps above.

## Logs: one place for all apps

Homebrew, Doom and Weather write their logs to one shared place on the unit, each in a folder of its own:

```
\HDD3\homebrew\logs\<App>\<program>.log
```

**If you make an app, please write its logs there too**, so that they can all be found together. [Where apps write their logs](docs/logging.md)
has the rules and a C file that does it for you.

## More information

* [Making and adding repositories](docs/repositories.md)
* [The Chinese dictionary](qml/i18n.js): how the screen is translated, and how to add words to it
* [Get your app listed by default](https://github.com/aaayd/SPAppstore-Repo#add-your-app): make a pull request to SPAppstore-Repo
* [Where apps write their logs](docs/logging.md): for everyone who makes an app
* [Updating the app](docs/updating.md)
* [Updates in the background](docs/background.md)
* [What Homebrew shares, if you say yes](docs/telemetry.md): the full list, and what is never sent
* [Automatic builds and releases](docs/releasing.md)
* [Technical notes](docs/technical.md): how it works, what is tested and what is still open

## Licence

[PolyForm Noncommercial 1.0.0](LICENSE.md): use it, change it and pass it on for any noncommercial purpose. Selling it, or
copies or changed versions of it, is not allowed. The source can be read by anyone, but this is not an "open source" licence.

> [!IMPORTANT]
> **It is strictly against the licence of this software to charge people for installing it.** The same goes for charging for, or for
> installing, any application that implements the repository solution of this software, in whole or in part, changed or not.

It does not cover the apps in anyone's repository: those are separate programs under their authors' own terms. The code
by others keeps its own licences ([THIRD-PARTY.md](THIRD-PARTY.md)).

## Credits

**Thank you** for your work and for sharing it:

* [OpenIHU](https://github.com/x119/OpenIHU)
* **Saki** ([sensus-capture](https://github.com/sls13n/sensus-capture))
* **madboydwg** ([vbf-usb-pack](https://github.com/madboydwg/vbf-usb-pack))

Licences of the code by others: [THIRD-PARTY.md](THIRD-PARTY.md).

SPAppstore is an independent project. It is not part of, affiliated with or endorsed by OpenIHU or Volvo Cars.
