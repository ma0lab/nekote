# Nekote

Your hands are on the keyboard. The button you want is way over there.

Tap the right Command key twice, and every button on screen gets a label.
Type the label, and Nekote clicks it for you. Hold Shift, and it right-clicks. Hold Command, and links open in a new tab. Type the last letter twice, and it double-clicks.

*Nekote* is Japanese for "cat's paw". When you're too busy, you say you'd even borrow a paw from the cat.
And no mouse survives a cat.

## Features

- Labels for buttons, links, text fields and the menu bar of the app in front
- Press the hotkey again for the Dock and the icons on the right side of the menu bar, even if the Dock is hidden
- Works in native apps, Electron apps and Chrome, with nothing to set up per app
- Labels use the keys your fingers reach most easily, or the ones you pick
- Press / for a palette that finds buttons on screen, opens apps, and runs anything in the menus of the app in front. Japanese names match as you type how they sound, such as `hozon` for 保存
- Press Tab to keep the labels coming, for clicking several things in a row
- W, A, S and D scroll the page, and work as arrow keys in menus you open with a label
- Works the same while you're typing in Japanese
- Your own hotkey, label letters, size, position and colors, all in a settings window
- No dependencies, just a small Swift app in your menu bar
- English and Japanese

## Not yet

- The palette can't find icons that have no name, and it misreads some Japanese words
- Scrolling finds pages, lists and sidebars, but not every box that scrolls, such as a short one inside a page
- No labels inside the panels that some menu bar icons open, such as Sound or Control Center
- Some websites draw their own dropdowns, and W, A, S and D don't work in all of them
- W, A, S and D stay letters in menus with a search field, such as Help
- Apps that draw their own screen, such as games, have nothing to label

## Install (macOS)

Install Xcode from the App Store and open it once, then double-click `build-app.command`.
It builds `Nekote.app` and puts it in your Applications folder.

Nekote needs the Accessibility permission to see buttons, read the labels you type, and click.
macOS asks for it on first launch. You can also find it in System Settings > Privacy & Security > Accessibility.

Without a signing certificate from Apple, you'll need to allow it again each time you rebuild.

It's made for macOS 14 or later, but I've only tried it on macOS 27.

## Controls

| Key | What it does |
| --- | --- |
| Right Command, twice | Show labels |
| Right Command, twice, while labels are showing | Move the labels to the Dock and the right side of the menu bar. Once more hides them |
| The letters on a label | Click it |
| Shift with the last letter | Right-click it |
| Command with the last letter | Command-click it, to open a link in a new tab or select several files |
| The last letter, twice | Double-click it. In a text field, the second one is typed as usual |
| W, A, S, D | Up, left, down and right, while a menu you opened with a label is showing |
| Delete | Take back a letter |
| Tab, while labels are showing | Keep going: new labels appear after each click. Press it again to go back to one click |
| /, while labels are showing | Open the palette. Type part of a name, then press Return to click the button, open the app, or run the menu item. If / is one of your label letters, it stays a label letter and the palette is off |
| Tab or the down arrow, in the palette | Move to the next match. The up arrow goes back |
| Command, in the palette | Show numbers on the first nine rows, and the same numbers on the buttons behind the palette. Press one while you hold Command to pick it |
| Delete, with nothing typed in the palette | Go back to the labels |
| Space, while labels are showing | Start scrolling the widest area. A frame shows you where |
| Tab, while you're scrolling | Move to the next area, such as a sidebar |
| W, A, S, D | Scroll up, left, down and right. Hold to keep going. Hold Shift first to jump half a page |
| Esc | Hide labels or the palette, or stop scrolling |

A mouse click, a scroll, or switching apps hides the labels too.
So does a shortcut such as ⌘W, which still works as usual. While labels are showing, Command with a label letter, / or Delete goes to the labels, not the app.
The palette lists buttons first, then apps, then menu items. For a button, Return works with Shift, Command and twice, just like the last letter. Press a number twice while you hold Command, and it double-clicks.
While the palette is open, only Command with Return, Delete or 1 to 9 stays with Nekote. Other shortcuts go to the app and hide everything. If you were still holding Command when you opened it, letters and the up and down arrows stay with Nekote too, until you type a letter without it.
The palette leaves out menu items you can't use right now. It also leaves out the ones that skip a confirmation, such as restarting without being asked first, and the ones with no shortcut that only show up while you hold a key such as Option.
While you keep going, the labels swap their colors. New ones wait until the screen settles, and until any menu you opened closes.
It ends when you hide the labels, start scrolling, or move to a text field, so you can type right away.
In the Dock, Shift opens the icon's menu, and the last letter twice or with Command is the same as once. Tab and Space do nothing there or in the menu bar.
If the Dock hides itself, Nekote moves the pointer to the edge of the screen to bring it out, then puts the pointer back.
While you're scrolling, a small WASD label stays on screen, and other keys do nothing.
A click, switching apps, or a shortcut such as ⌘C stops scrolling too. Show the labels again to go straight back to clicking.

## Settings

Click the cat ears in the menu bar and choose Settings. Changes apply right away.

For the label letters, pick Recommended, Home row, or Custom to choose your own keys on a keyboard.
The first keys you pick get the shorter labels.

Everything is saved in `~/.config/nekote/config.json`, so you can edit the file instead. Changes apply as soon as you save.

| Name | Default | |
| --- | --- | --- |
| `hotkey` | `double rightcmd` | Or a combination, such as `shift+cmd+space` |
| `labelCharacters` | `FJDKSLAVMEIGH` | The earlier letters get the shorter labels |
| `label` | | `fontSize`, `textColor`, `typedColor`, `backgroundColor`, `position` (`topLeft`, `topRight`, `bottomLeft` or `bottomRight`) |
| `excludedApps` | none | Bundle IDs, such as `com.apple.finder` |

For a double tap, pick one of `leftcmd`, `rightcmd`, `leftshift`, `rightshift`, `leftoption`, `rightoption`, `leftctrl` or `rightctrl`.

## Privacy

Nekote never goes online.
It takes your keystrokes only while labels are showing or about to, or you're scrolling, and for about two seconds after you pick a label. If a menu opens, it keeps taking them until the menu closes.
It never writes down what you typed.
Its log has just the app's bundle ID, counts, sizes and timings.

## Development

```bash
swift test
NEKOTE_APP_FOLDER=/tmp ./build-app.command
```

I like building this on my own, so I don't accept pull requests.

## License

GPL-3.0-or-later
