MOSAICUS MAXIMUS: GOOGLE PLAY STORE LISTING PICTURES

The pictures the Google Play store listing needs, ready to upload in Play Console (play.google.com/console). Open the
app, then Store presence > Main store listing > Graphics.

The pictures are made by python tools/phone/make_store_art.py (add --play to make only this folder's), which has
the game render each scene with its phone interface (--phone), so they always match the game. Run it again after the
art or the interface changes, then look at every picture; contact_sheet.png beside this file shows the eight phone
screenshots side by side at a quarter of their size, to check the captions still read small.

Each screenshot shows one feature under a short caption. The caption is a band of the game's own paper panel across
the top, 72 interface pixels tall, with the words in the game's own pixel font at three times its size, drawn by the
game itself (--store-caption). Under it is the scene as a 20:9 phone shows it (1920 by 864, or 2560 by 1152 on the
10-inch tablet), so the caption never covers the interface or the play. Everything is drawn at a whole number of
screen pixels to the game pixel (the interface and the caption 3 times on the phone and the 7-inch tablet and 4 times
on the 10-inch tablet), the mosaic floors are laid at the screen's own resolution, as the game always does, and nothing
is resized with smoothing.


APP ICON

icon_512.png   512x512, 32-bit PNG, every pixel opaque.
               The game's icon: a red flower on white marble inside a black band, laid tile by tile by the game's own
               floor renderer at 512 by 512, the same mosaic as the launcher icon without its rounded rim. It fills the
               whole square, because Google rounds the corners and adds the shadow itself.
               Meets: 512x512 32-bit PNG, at most 1024 KB (this one is 236 KB).


FEATURE GRAPHIC

feature_graphic_1024x500.png   1024x500, 24-bit PNG, no alpha.
               A sea floor laid by the game at exactly 1024 by 500: two dolphins leap at the sides of the logo, and
               under it an octopus swims between two fish and two scallop shells, inside a blue wave border. The logo
               is laid over it at twice its pixel size, as on the Steam capsules. No badges and no text but the logo.
               Meets: 1024x500, JPEG or 24-bit PNG without alpha.


PHONE SCREENSHOTS (phone_screenshots/, all 1920x1080 landscape, 24-bit PNG)

Upload them in this order; the first three show the game's loop: lay, design, please the client.

01_lay_a_mosaic.png        "Lay a mosaic, tile by tile"
                           A sea floor for the baths being laid: two dolphins, an octopus and two fish are down, and
                           white marble is swept in round them, the tiles flying into place under the brush ring. The
                           stone tray is below and the zoom buttons at the side. The script takes a burst of frames
                           and keeps the first with three fifths of the white laid.
02_design_floors.png       "Design floors your clients ask for"
                           The design table: two doves facing each other across a flower on Livia's bedroom floor,
                           the flower picked with the turn, mirror, bigger, smaller, Pair and remove buttons over it,
                           her wishes ticked, five stars, and Start laying ready.
03_clients_smile.png       "Make your clients smile"
                           The finished sea floor in the bath's changing room, beside Gaius's card: five stars,
                           "Children try to pick it up off the floor.", both wishes ticked, the pay and the
                           reputation.
04_workshop_and_dog.png    "A cozy workshop with your dog"
                           The workshop on a sunny afternoon with its plants, wine jars and lamps, and the dog just
                           patted, standing up in its basket, under the phone's top bar.
05_dig_up_old_floors.png   "Dig up lost Roman floors"
                           An old guard dog floor under a house, half scraped clean with the trowel: the dog and its
                           red collar are out and the letters of CAVE come up through the dirt. The script takes a
                           burst and keeps the first frame with less than half the dirt left.
06_client_wishes.png       "Every client wants something new"
                           Widow Cornelia comes in for an entrance hall floor: her story, what she wants, and the
                           price slider with Shake on it.
07_new_stones.png          "Unlock new stones and patterns"
                           The chapters book open at chapter 4, Glass and gold: its story and peacock on the left,
                           and the new stones, patterns, rooms and client it brought on the right.
08_a_seaside_town.png      "Explore a seaside Roman town"
                           The town on the Bay of Naples: the forum, the harbour, the baths, the villas on the hill,
                           the temple of Venus and the rival workshop.

Meets: 2 to 8 phone screenshots, JPEG or 24-bit PNG without alpha, each side 320 to 3,840 px, 16:9. A game needs at
least three 16:9 landscape screenshots of at least 1920x1080 to be shown in Google Play's game recommendations; all
eight qualify.


TABLET SCREENSHOTS

tablet_7_inch_screenshots/    1920x1080 landscape (16:9), 24-bit PNG
tablet_10_inch_screenshots/   2560x1440 landscape (16:9), 24-bit PNG

Each folder holds the phone's eight pictures in the same order with the same captions. The 7-inch tablet has the
phone's size, so its pictures are the phone's own; the 10-inch tablet's are drawn 4 times instead of 3, so every
picture shows exactly what the phone's does, with finer floors.

01_lay_a_mosaic.png
02_design_floors.png
03_clients_smile.png
04_workshop_and_dog.png
05_dig_up_old_floors.png
06_client_wishes.png
07_new_stones.png
08_a_seaside_town.png

Meets: up to 8 screenshots for each tablet size, JPEG or 24-bit PNG without alpha, each side 320 to 3,840 px, the long
side at most 2.3 times the short one. They are 16:9, as Google's large-screen guidance asks for a game to be featured
on tablets.


NOT MADE HERE

- The listing's text (app name, short description and full description) is in listing.txt in this folder, and the
  answers for Play Console's App content forms (content rating, data safety, privacy policy and the rest) are in
  app_content_answers.txt beside it.
- A promo video, optional, given as a YouTube link.
- Chromebook and Android XR screenshots, optional.
