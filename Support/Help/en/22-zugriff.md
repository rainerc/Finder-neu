# Access and the App Store Version
@symbol: lock.open
@section: Settings and Help
@keywords: App Store, sandbox, allow access, grant, Macintosh HD, drive, network, command line, administrator, Full Disk Access

@nur direkt
TwinPanes comes in two editions: directly from the website and from the Mac App Store. This topic only applies to the **App Store version**.
@ende
@nur store
This topic explains what is different in the App Store version of TwinPanes.
@ende

## Why do I have to grant access to folders?

Apps from the App Store run in a “sandbox”: they may only open locations you explicitly grant. That is why TwinPanes asks for your startup disk the first time it launches.

1. In the welcome window, click **Grant Disk Access …**.
2. Choose “Macintosh HD” on the left (or simply keep the folder “/” that is shown).
3. Click **Allow Access**.

The access is remembered, also after restarts and updates.

## External drives and network shares

Every additional drive needs its own grant. If you open a location without access, the pane shows **Allow Access …** – use it to choose the drive or folder. All grants are listed under **Settings → Access**, where you can add or remove them.

> Protected folders such as Mail or Messages stay locked even with access granted. That’s why this edition doesn’t show the **Trash**: open it from the Trash icon in the Dock, and put items back or empty it there. Moving items to the Trash ({{key:trash}}) works as usual.

## What is missing in the App Store version?

Apple does not allow some things inside the sandbox. The App Store version therefore does not include:

| Feature | Reason |
| --- | --- |
| Command line below the panes | no shell commands in the sandbox |
| Buttons with shell commands | as above; buttons for apps still work |
| Run command in Terminal | controlling other apps is not allowed (“Open Terminal here” works) |
| Finder info window | as above; TwinPanes’ own info window works |
| Changing owner/tags with the administrator password | administrator privileges are not allowed |

@nur direkt
If you need these features, use the version downloaded directly from the website.
@ende
