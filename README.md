# Listing Photo Prep

Get phone photos ready for Mercari, eBay and Poshmark in one step: upright, square, brighter, and with your home location removed.

![Listing Photo Prep: a sideways, dim phone photo with GPS turned into a square, bright listing photo](cover.png)

Drag a folder of photos onto one file. A few seconds later there's a **Ready to List** folder next to them with square, gently brightened, upload-ready JPGs. The GPS location and other hidden data are removed from every new copy, and your original photos are never changed.

## What it does

For every photo, it:

- **Turns it upright.** Phone photos often show up sideways on a PC because of a hidden rotation tag. This fixes that.
- **Fixes upside-down overhead shots.** When you shoot looking straight down at a table, the phone can't tell which way is up and often saves the photo upside down or sideways. The tool reads the text on your item (titles, labels, logos) with the text recognition built into Windows, and turns the photo so the text reads the right way. The summary lists every photo it turned.
- **Crops it square**, centered. Optionally, it can find the item on a plain background and center on it.
- **Brightens it gently and adds a little contrast.** Photos taken in dim rooms get lifted. Well-lit photos barely change. One tone curve is applied equally to red, green and blue, so whites stay white and colors stay accurate.
- **Resizes it** to 1600 × 1600 (or 1080 / 2048) and saves a high-quality JPG.
- **Removes GPS location and all other hidden data** (phone model, serial number, date and time). Photos straight from a phone can reveal where you live. These copies don't.
- **Names the copies in order**: `item_01.jpg`, `item_02.jpg`, … or uses the folder name, e.g. `Blue_Nike_Hoodie_01.jpg`, if you name folders by item.

The results go into a new **Ready to List** folder. Nothing is ever changed, moved or deleted in your original photos. Everything happens on your PC, and nothing is uploaded.

## Before and after

Left: the same crop without brightening. Right: what the tool saves. Grays stay neutral and colors keep their hue; dark photos are lifted the most.

![Before and after brightening](before-after.jpg)

## Requirements

- Windows 10 or 11. It uses the image tools built into Windows, so there's nothing else to install.
- For HEIC (iPhone) photos, Windows needs two add-ons from the Microsoft Store: **HEIF Image Extensions** (free) and **HEVC Video Extensions**. If they're missing, HEIC photos are skipped with a message that explains what to do. JPG and PNG photos always work.

## Download

Get **Listing-Photo-Prep.zip** from the [latest release](../../releases/latest), or click **Code > Download ZIP** on this page.

## Setup

1. Unzip the download anywhere, for example to `Documents\Listing Photo Prep`. (Right-click the zip, choose **Extract All**.) Keep the files together.
2. Optional: right-click `Prep Listing Photos.bat` > **Show more options** > **Send to** > **Desktop (create shortcut)**.

## How to use

- **Option A:** drag a folder of photos (or a few photos) onto `Prep Listing Photos.bat` or its shortcut.
- **Option B:** double-click `Prep Listing Photos.bat`, drag a folder into the window and press Enter. It keeps asking for more folders. Press Enter on an empty line to close it.

The window stays open at the end with a summary: how many photos are done, which were skipped and why, and where the results are.

**Several items at once:** put each item's photos in its own folder (`Blue Nike Hoodie`, `Coach Bag`, …) inside one folder, and drag that outer folder in. Each item gets its own **Ready to List** folder with its own names.

The first time, Windows may show "Windows protected your PC". Click **More info** > **Run anyway**. The tool is a plain-text script, so you can open [Prep-ListingPhotos.ps1](Prep-ListingPhotos.ps1) in Notepad and read it first.

## Settings

Double-click `Prep Listing Photos.bat`, type **S** and press Enter. You can choose:

- **Brighten:** on (default) or off
- **Auto-upright** (turn upside-down or sideways photos by reading the text on the item): on (default) or off
- **Size:** 1080, 1600 (default) or 2048 pixels
- **Shape:** square with a center crop (default), square centered on the item, or keep the original shape
- **White border:** off (default) or on
- **File names:** folder name (default), always `item_01.jpg`, or your own prefix

Your choices are saved and used every time, including when you drag folders onto the icon.

## Advanced (PowerShell)

```powershell
.\Prep-ListingPhotos.ps1 "C:\Photos\Blue Hoodie"              # standard settings
.\Prep-ListingPhotos.ps1 "C:\Photos\Blue Hoodie" -NoBrighten  # don't brighten
.\Prep-ListingPhotos.ps1 "C:\Photos\Blue Hoodie" -NoAutoUpright  # don't turn photos by reading text
.\Prep-ListingPhotos.ps1 "C:\Photos\Blue Hoodie" -Size 2048   # 1080, 1600 or 2048
.\Prep-ListingPhotos.ps1 "C:\Photos\Blue Hoodie" -KeepAspect  # don't crop square
.\Prep-ListingPhotos.ps1 "C:\Photos\Blue Hoodie" -AutoCrop    # center on the item (plain backgrounds)
.\Prep-ListingPhotos.ps1 "C:\Photos\Blue Hoodie" -Border      # small white border
.\Prep-ListingPhotos.ps1 "C:\Photos\Blue Hoodie" -Prefix sku123
.\Prep-ListingPhotos.ps1 -Setup                               # choose and save settings
```

Options on the command line override the saved settings. `-Quality 70-100` sets the JPG quality (default 92).

## Limitations

- **Auto-upright needs readable text on the item.** It works well for games, movies, books, boxes and anything with a label. A plain sweater or a photo where the only text runs sideways (like the spines of a stack of cases) has nothing to go on, so the photo is left as it is. It only turns a photo when the text clearly says so, because a wrong turn is worse than none.
- **"Find the item" needs a plain background** (a sheet, poster board or wall, even if it's unevenly lit). On a busy background it uses a normal center crop and says so in the summary.
- **Square crops cut off the sides** of tall or wide photos. If the item doesn't fit, use **Keep the original shape** or step back when you take the photo.
- **It doesn't fix white balance.** A yellow cast from a warm bulb stays yellow. That's deliberate: automatic color "fixes" are what make buyers say the color is off. Use daylight or a daylight bulb for the truest colors.
- **Small photos aren't enlarged.** A photo smaller than the chosen size is saved at its own size, because enlarging only makes it blurry.
- It works on the photos in the folder you drop and in the folders one level inside it. It doesn't dig deeper than that.
- Dragging hundreds of separate photos onto the icon can hit a Windows limit on how much can be dropped. Drag the folder instead.

## Troubleshooting

- **A photo is still upside down or sideways:** the tool couldn't read enough text on it. Open the original photo in the Windows **Photos** app, click **Rotate** until it's upright, close it, and run the tool again. (This rotates your original, which is your choice; the tool itself never changes it.) To avoid it, tilt the phone slightly instead of holding it perfectly flat, so it can tell which way is up.
- **A photo was turned the wrong way:** turn **Auto-upright** off in Settings for that batch. If you can, [open an issue](../../issues) describing the kind of photo, so the rules can be improved.
- **HEIC photos are skipped:** install **HEIF Image Extensions** and **HEVC Video Extensions** from the Microsoft Store, then run the tool again. Or, on your iPhone, choose Settings > Camera > Formats > **Most Compatible** to take JPG photos, or Settings > Apps > Photos > Transfer to Mac or PC > **Automatic** to have photos converted when you copy them.
- **"Can't find Prep-ListingPhotos.ps1":** you opened the tool from inside the zip. Extract the whole zip first and use the .bat in the extracted folder.
- **A new folder called "Ready to List 2" appeared:** a **Ready to List** folder with files in it already existed, so the tool made a new one instead of overwriting anything.
- **Photos look too bright, or you prefer them as shot:** turn brightening off in Settings.
- **The window shows an error:** copy the message. It usually names the problem. You can also [open an issue](../../issues) here.

## Privacy

Everything runs on your own PC. No photos, settings or other data are sent anywhere. Saved settings are kept in `%APPDATA%\Listing Photo Prep\settings.json`.

## Disclaimer

Provided as-is, with no warranty. The tool only reads your original photos and writes new files into a separate folder, but keep backups of photos that matter, as with any software. Check your photos before listing.

## License

MIT. Free to use, change and share. See [LICENSE](LICENSE).

Also available on [Gumroad](https://suiteskills.gumroad.com/l/listing-photo-prep).
