# GuildCraft - WoW Guild Crafting Directory Addon

A World of Warcraft addon that lets guild members share their profession recipes,
so anyone in the guild can search and find who can craft what they need.

---

## Features

- 🔍 **Search** any recipe name to see which guild members can craft it
- 👥 **Automatic sharing** — data is shared when you log in
- 🟢 **Online indicator** — see at a glance who is currently online
- 🎨 **Class-colored names** for quick visual scanning  
- 📋 **Item tooltip integration** — hover any item in-game to see guild crafters
- 🔄 **Live updates** — UI refreshes when new guild data arrives
- 💾 **Persistent storage** — data survives log-outs via SavedVariables

---

## Installation

### Step 1 — Download Required Libraries

GuildCraft depends on the **Ace3** library collection. You need these 5 libraries:

1. [AceAddon-3.0](https://www.wowace.com/projects/ace3)
2. [AceEvent-3.0](https://www.wowace.com/projects/ace3)
3. [AceComm-3.0](https://www.wowace.com/projects/ace3)
4. [AceSerializer-3.0](https://www.wowace.com/projects/ace3)
5. [LibStub](https://www.wowace.com/projects/libstub)

Download the full **Ace3** package — it contains all of them.

### Step 2 — Set Up the Libs Folder

Inside the `GuildCraft/Libs/` folder, create one subfolder per library:

```
GuildCraft/
  Libs/
    LibStub/
      LibStub.lua
    AceAddon-3.0/
      AceAddon-3.0.lua
    AceEvent-3.0/
      AceEvent-3.0.lua
    AceComm-3.0/
      AceComm-3.0.lua
    AceSerializer-3.0/
      AceSerializer-3.0.lua
```

Copy the `.lua` files from the Ace3 download into the correct subfolders.

### Step 3 — Install the Addon

Copy the entire `GuildCraft` folder to your WoW AddOns directory:

**Windows:**
```
C:\Program Files (x86)\World of Warcraft\_retail_\Interface\AddOns\GuildCraft\
```

**Mac:**
```
/Applications/World of Warcraft/_retail_/Interface/AddOns/GuildCraft/
```

### Step 4 — Enable in WoW

1. Launch WoW
2. On the character select screen, click **"AddOns"** (bottom-left)
3. Find **GuildCraft** in the list and check the box
4. Log in

---

## How To Use

### First Time Setup (You)
1. Open any of your profession windows (e.g. Blacksmithing)
2. GuildCraft will auto-detect and scan your recipes
3. Your data is automatically shared with online guild members

### Slash Commands

| Command | What it does |
|---------|-------------|
| `/gc` | Open / close the GuildCraft window |
| `/gc scan` | Manually scan your professions now |
| `/gc share` | Re-broadcast your data to the guild |
| `/gc reset` | Clear all stored guild data |
| `/gc help` | Show command list |

### Searching
- Type any item or recipe name in the search box
- Use the **Profession** dropdown to filter by profession type
- Check **"Online only"** to show only currently online crafters
- Click **"Request All"** to ask all online guild members to share their data

### Getting Guild Data
When you first install, you won't have any guild data yet. Hit **"Request All"**
to broadcast a request — every online guild member who also has GuildCraft will
respond with their data within a few seconds.

### Tooltip Integration
Hover over any item in your bags, the AH, or anywhere in-game. If any guild
member can craft it, you'll see a **"Guild Crafters"** section at the bottom
of the tooltip showing who can make it (with online status).

---

## How the Data Sharing Works

WoW doesn't let addons read other players' professions directly. Instead:

1. **Each player** scans their own recipes locally
2. **When you log in**, GuildCraft broadcasts your recipe list to the guild
   using WoW's built-in addon messaging channel (`GUILD`)
3. **Everyone online** receives and stores each other's data
4. Data is saved to disk (`SavedVariables`) so it persists between sessions

This means data is only as fresh as the last time that player logged in with
GuildCraft installed. The "last updated" time helps you know if data is stale.

---

## File Structure

```
GuildCraft/
├── GuildCraft.toc          # Addon manifest (tells WoW what files to load)
├── GuildCraft.lua          # Main entry point, slash commands
├── Core/
│   ├── Database.lua        # Saves/reads data from SavedVariables
│   ├── Scanner.lua         # Scans YOUR professions via C_TradeSkillUI
│   ├── Messaging.lua       # Sends/receives data between guild members
│   └── Search.lua          # Query and filter logic
├── UI/
│   ├── MainFrame.lua       # The main window UI
│   └── Tooltip.lua         # Adds crafting info to item tooltips
└── Libs/                   # Third-party libraries (you add these)
    ├── LibStub/
    ├── AceAddon-3.0/
    ├── AceEvent-3.0/
    ├── AceComm-3.0/
    └── AceSerializer-3.0/
```

---

## Troubleshooting

**"Could not register addon prefix"**  
Too many addons are using messaging. Try disabling other addons temporarily.

**No guild data showing up**  
Click "Request All" with guild members online who also have GuildCraft.
Data only comes from players who have the addon installed.

**Recipes are missing**  
Open each of your profession windows manually — GuildCraft auto-scans when
a profession window is opened. Then use `/gc share` to re-broadcast.

**UI not appearing**  
Make sure all 5 Ace3 libraries are installed correctly in the `Libs/` folder.
Check for errors with `/console scriptErrors 1`.
