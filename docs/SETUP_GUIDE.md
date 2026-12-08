# Lanternfall: launch guide, step by step

This is the whole list of things that need you, in order. Each step says exactly where to click.
If anything looks different from what's written here, or something turns red, take a screenshot or copy the
text and send it to Claude in the project chat.

**Already done for you:** the sound is uploaded and its ID is in the game (`91142296189115`). The icon,
thumbnails and store description are ready in this repo.

---

## Step 1. Get the newest version of the game onto your computer (2 minutes)

1. Open the pull request Claude sent you on GitHub and click the green **Merge pull request** button, then
   **Confirm merge**. (If it says "Merged" already, skip this.)
2. Get the new files onto your computer, whichever way you got them the first time:
   - **GitHub Desktop:** open it, pick the `Blox-Adventures` repository, click **Fetch origin**, then **Pull origin**.
   - **Command line:** in the project folder run `git pull`.
   - **Downloaded a ZIP:** go to github.com/kuberrr0/Blox-Adventures, click the green **Code** button, then
     **Download ZIP**, and unzip it over your old folder.

## Step 2. Open the game in Studio (2 minutes)

1. Open the project folder in a terminal (on Windows: open the folder, click the address bar, type `cmd`, press Enter).
2. Type `rojo serve` and press Enter. Leave this window open.
3. Open **Roblox Studio** and make a new **Baseplate**. In the **Explorer** (right side), click the part named
   `Baseplate` under Workspace and press **Delete**.
4. Click the **Plugins** tab, then **Rojo**, then **Connect**. The Explorer fills up with the game's folders.

## Step 3. Add the 3D models (about 10 minutes, one time only)

The game works without this, but you'll see grey blocks instead of horses, houses and armour.

1. In the **Explorer**, right-click **ReplicatedStorage**, choose **Insert Object**, then **Folder**.
   Rename the new folder to `Assets` (right-click it, **Rename**).
2. Click the **Home** tab (or **File** menu), then **Import 3D**.
3. Go to your project folder, open `assets`, then `bundles`, and pick `Lanternfall_Creatures.glb`.
4. In the import window, leave everything as it is and click **Import**. A model appears in **Workspace**.
5. Do the same for `Lanternfall_Characters.glb` and `Lanternfall_Props.glb`.
6. In the Explorer, drag each of the three new models from **Workspace** onto the `Assets` folder.
7. Click **Lighting** in the Explorer. In the **Properties** window (bottom right), find **LightingStyle** and
   set it to **Realistic**. Make sure **PrioritizeLightingQuality** just below it is ticked.

If the Properties or Explorer window is missing, open the **View** tab and click **Explorer** or **Properties**.

## Step 4. Play test (as long as you like)

1. Click the big **Play** button (Home tab).
2. Open the **Output** window (**View** tab, **Output**). If you see any **red** text, copy it and send it to
   Claude. That's the most useful thing you can do: Claude can't run Studio, so you are its eyes.
3. Things to try: fight the raiders near the start, press **F1** for the controls, tame a horse north of
   Millbrook, press **H** to call it. The full checklist is in `docs/STUDIO.md`.
4. Press **Stop** when you're done.

## Step 5. Publish and turn on saving (3 minutes)

1. **File**, then **Publish to Roblox**. Pick **Create new experience**, name it **Lanternfall**, click **Create**.
2. **Home** tab, then **Game Settings**, then **Security**. Turn on **Enable Studio Access to API Services**.
   Click **Save**. Now progress saves between sessions.
3. Every time you change something later: **File**, then **Publish to Roblox** again.

## Step 6. Set up the store page (10 minutes)

Go to **create.roblox.com**, then **Creations**, and click **Lanternfall**.

1. **Name and description:** in the left menu, open the experience's **Basic Info** (under Configure). Copy the
   name and description from `docs/STORE_PAGE.md`. Pick the genre listed there. Save.
2. **Icon:** in the same settings, upload `assets/marketing/icon_512.png` as the icon.
3. **Thumbnails:** in the left menu go to **Places**, click the place, then **Thumbnails**. Upload
   `assets/marketing/thumbnail_1_hollowmere.png`, `thumbnail_2_boss.png` and `thumbnail_3_rift.png`.
   Put the boss one first: it's the most eye-catching.

New images go through Roblox moderation, which usually takes a few minutes.

## Step 7. Go public (5 minutes, plus any wait for Roblox)

Roblox has two requirements before a game can be public:

1. **Your account must be eligible.** Either finish **ID Verification** (Roblox Settings, **Account Info**,
   **Verify My Age**) or have made a real-money Robux purchase or gift-card redemption. You can check at
   create.roblox.com/settings/eligibility/public-publish.
2. **The game needs a maturity label.** On the experience's page in create.roblox.com, open
   **Audience** (or **Questionnaire**) and fill in the **Maturity & Compliance questionnaire**. Answer honestly:
   Lanternfall has mild fantasy fighting with no blood (enemies turn to ash), no gambling, no romance,
   and no paid items. It will most likely be rated **Mild**.

Then go to the experience's **Settings** (or Studio: **Game Settings**, **Permissions**) and set it to **Public**.
Done: anyone can find and play Lanternfall.

---

### If something goes wrong

| What you see | What to do |
|---|---|
| `rojo` is "not recognized" | Rojo isn't installed in that terminal. Send Claude a screenshot. |
| Rojo plugin says it can't connect | Make sure the `rojo serve` window is still open, then click Connect again. |
| No sound | The Output says `no sound uploaded yet` (you're on an old copy, redo Step 1) or shows a failed asset load (the audio is still in moderation, wait a bit). |
| Everything is grey blocks | Step 3 isn't done, or the models aren't inside `ReplicatedStorage.Assets`. |
| Progress doesn't save | Step 5.2 is off, or the place isn't published. |
| Anything red in Output | Copy it and send it to Claude. |
