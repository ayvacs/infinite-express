<div align="center">
    <img alt="Infinite Express banner"
         src="branding/gh-banner.png"
         width="100%" />
</div>

<h2 align="center">
    Published for free on <a
        target="_blank"
        href="https://ayvacs.itch.io/infinite-express">itch.io</a>!
</h2>

**Infinite Express** is an infinitely long, increasingly difficult, train robbery game made for the [2026 3x3x3 Game Jam](https://itch.io/jam/3x3x3-jam). Fight your way car-by-car using `WASD` and `IJKL` before the passengers strike!

A game jam is a time-limited event where the participants make and publish a playable video game from scratch. This specific jam lasted three days only; restricted participants to using three colours; and had three themes:

* Asymmetrical
* Only One Life
* Rule of Threes

The game is written in the **Godot 4** engine. This is my first Godot project and my first game jam ever, and I had a lot of fun learning the engine's programming language, [GDScript](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_basics.html)!

<div align="center">
    <img alt="Image showcasing the player (left) and three enemies (right) who each have a button indicator over their head showing you which button to press to defeat them."
         src="branding/gh-enemies.png"
         width="70%" />
</div>

# Technical highlights

* #### Three-tone shader with crosshatching
    * Full post-processing layer that calibrates the entire game world into three configurable tones
    * Renders full diagonal crosshatching across midtones, dynamically selecting the hatch thickness, based on the brightness of the pixel

* #### Procedural level generation
    * 3 days is far too short to design levels, so I made the game infinitely long.
    * Every train car and character is procedurally generated at runtime


* #### Visuals and soundscape
    * The game world is animated as much as possible, from the train to the characters to the background environment.
    * Some character animations include breathing, running, and knockback.
    * Most everything is drawn in engine, avoiding external sprite sheets (because I'm not the best at pixel art and this was a solo project).
    * A custom chiptune audio engine is used that synthesizes sound effects into memory.

* #### Difficulty
    * Time limit for each room dynamically changes according to the required hit counts for all enemies in a car, ensuring that every room is completable.
    * The difficulty of the game increases the longer you play.
    * Some harder enemies change the key you need to press to attack them at random, making them more difficult to beat and requiring constant attention.
    * The pressure escalates if you slip up, with time penalties for pressing the wrong key.

<div align="center">
    <img alt="Image showcasing the game's custom shading engine, with a train in front of a mountain backdrop."
         src="branding/gh-shader.jpg"
         width="90%" />
</div>

# Attributions

| Description | Link |
| - | - |
| Mountain background | Taken by Michael Gäbler and licensed under [Creative Commons Attribution 3.0 Unported](https://commons.wikimedia.org/wiki/File:Willow_Flats_area_and_Teton_Range_in_Grand_Teton_National_Park.jpg) |
| Font | Syne Mono by Bonjour Monde, Lucas Descroix and licensed under the [Open Font License](https://fonts.google.com/specimen/Syne+Mono/about) |
| Music | Pixel Mist by NoahBroah is [free to use](https://pixabay.com/music/ambient-pixel-mist-473049/). |

# Build

Building is done via GNU Make. Latest Godot 4 must be installed and on your system PATH. The project is built to `dist/`.

```bash
make          # Make everything
make windows  # Export to x86_64 Windows executable
make mac      # Export to universal macOS DMG
make web      # Export to WebAssembly/HTML5
```