# TMNT: The Cowabunga Collection ReShade Suite

A collection of historically informed ReShade presets for **Teenage Mutant Ninja Turtles: The Cowabunga Collection**.

The suite provides separate visual treatments for:

- Teenage Mutant Ninja Turtles arcade
- Teenage Mutant Ninja Turtles: Turtles in Time arcade
- Nintendo Entertainment System
- Super Nintendo Entertainment System
- SEGA Genesis / Mega Drive
- Nintendo Game Boy
- Nintendo Game Boy Color

The goal is not simply to add scanlines or make the image look older. Each preset was calibrated around the characteristics of its original display format, including composite-video behaviour, CRT beam structure, phosphor masks, LCD pixel structure, colour response, and motion persistence where appropriate.

## Downloads

Download the package matching the resolution at which the game will persistence where appropriate.

## Downloads actually run:

- `1920x1080`
- `2560x1440`
- `3840x2160`
- `4096x2160`

Each resolution package is self-contained.

The packaged downloads are available from the repository's **Releases** page.

## Resolution Recommendations

### 4096x2160

The original reference calibration and preferred presentation for compatible displays.

### 3840x2160

Recommended for standard 4K displays. Visually very close to the 4096x2160 reference.

### 2560x1440

Strongly supported. It retains most of the intended CRT and LCD structure, although fine phosphor and beam detail cannot be resolved as precisely as at 2160p.

### 1920x1080

Supported, but represents a significant visual downgrade from 1440p and 2160p. Detailed CRT shaders such as CRT-Royale have fewer output pixels available for scanlines, beam shaping, and phosphor structure.

A higher base resolution is recommended even when the final display resolution is lower, provided performance and display scaling allow it.

Resolutions below 1080p are not supported by this suite. At 720p or 800p, a simpler shader such as GTU may produce a more convincing result than a detailed phosphor-mask simulation.

## Installation

1. Install the current version of [ReShade](https://reshade.me/) for the game's executable.

2. Download the package matching your intended game resolution.

3. Extract the contents of that package into the main Cowabunga Collection installation directory.

4. Launch the game and open the ReShade interface.

5. Select the preset corresponding to the system or arcade game currently being played.

The included presets are:

```text
00. Cowabunga Collection Hub.ini
01. Arcade, Teenage Mutant Ninja Turtles (1989).ini
02. Arcade, Teenage Mutant Ninja Turtles - Turtles in Time arcade.ini
03. Super Nintendo Entertainment System.ini
04. SEGA Genesis - Mega Drive.ini
05. Nintendo Entertainment System.ini
06. Nintendo Game Boy.ini
07. Nintendo Game Boy Colour.ini
