/*
    DMG_Reflective_LCD_v11_0_Accuracy.fx

    Accuracy-oriented ReShade simulation of the original Nintendo Game Boy
    DMG reflective dot-matrix LCD, tailored to TMNT: The Cowabunga Collection.

    Optical model:
      1. Exact 160x144 source capture
      2. Pixel Perfect 14x14 LCD elements in a 15x15 output-cell footprint
      3. Gap-only adjacent-cell integration
      4. Separable sigma-4 Gaussian reflector shadow
      5. Textured reflective background and LCD ink compositing
      6. Seven-frame LCD response-time simulation
      7. Fixed panel-space material carrier based on high-resolution DMG
         close-up references
      8. Very restrained cell-coherent diffusion and gap variation

    Final accuracy calibration:
      Screen light / contrast:         0.80 / 0.80
      Background texture strength:     0.25
      Background texture smoothing:    0.75
      Panel material strength:         1.50
      Crystalline carrier base:        0.020
      Cell-coherent diffusion base:    0.30
      Differential gap variation base: 0.06
      LCD response latency:             0.33

    Recommended game settings:
      Cowabunga palette: Raw / greyscale
      Cowabunga LCD filter: Off

    Place DMG_background.png and DMG_panel_material.png in the ReShade texture
    search path.

    Based on:
      Game Boy Dot Matrix Shader v1.2
      Copyright (C) 2013 Harlequin
      Copyright (C) 2024-2026 Matt Akins
      GPL-3.0-or-later

    This adaptation is distributed under GPL-3.0-or-later.
*/

#include "ReShade.fxh"

// -----------------------------------------------------------------------------
// Source and display
// -----------------------------------------------------------------------------

uniform float SourceWidth <
    ui_type = "drag";
    ui_min = 1.0;
    ui_max = 1024.0;
    ui_step = 1.0;
    ui_category = "Source";
    ui_label = "Source width";
> = 160.0;

uniform float SourceHeight <
    ui_type = "drag";
    ui_min = 1.0;
    ui_max = 1024.0;
    ui_step = 1.0;
    ui_category = "Source";
    ui_label = "Source height";
> = 144.0;

uniform float InputGamma <
    ui_type = "slider";
    ui_min = 0.50;
    ui_max = 2.00;
    ui_step = 0.01;
    ui_category = "Source";
    ui_label = "Input activation gamma";
> = 0.95;

uniform float InputBlack <
    ui_type = "slider";
    ui_min = -0.20;
    ui_max = 0.30;
    ui_step = 0.005;
    ui_category = "Source";
    ui_label = "Input black point";
> = 0.00;

uniform float InputWhite <
    ui_type = "slider";
    ui_min = 0.70;
    ui_max = 1.20;
    ui_step = 0.005;
    ui_category = "Source";
    ui_label = "Input white point";
> = 1.00;

// -----------------------------------------------------------------------------
// Foreground dot matrix
// -----------------------------------------------------------------------------

uniform bool PixelPerfectCells <
    ui_category = "Dot matrix";
    ui_label = "RetroArch Pixel Perfect cells";
    ui_tooltip = "Uses the integer-mode geometry from the RetroArch reference: one exact output-pixel gap per 15x15 source cell. Pixel size, softness, sharpness, and origin alignment are ignored while enabled.";
> = true;

uniform float PixelPerfectGapPixels <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 3.00;
    ui_step = 1.00;
    ui_category = "Dot matrix";
    ui_label = "Pixel Perfect gap";
    ui_units = "output px";
> = 1.00;

uniform float PixelSize <
    ui_type = "slider";
    ui_min = 0.20;
    ui_max = 1.10;
    ui_step = 0.01;
    ui_category = "Dot matrix";
    ui_label = "Pixel size";
    ui_tooltip = "RetroArch reference default: 0.80";
> = 0.94;

uniform float PixelSoftness <
    ui_type = "slider";
    ui_min = 0.20;
    ui_max = 5.00;
    ui_step = 0.05;
    ui_category = "Dot matrix";
    ui_label = "Pixel softness";
    ui_tooltip = "Controls the sigmoid edge transition. RetroArch reference default: 1.00";
> = 1.00;

uniform float PixelEdgeSharpness <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 1.00;
    ui_step = 0.01;
    ui_category = "Dot matrix";
    ui_label = "Pixel edge sharpness";
    ui_tooltip = "Blends linear geometric coverage with the sharpened sigmoid result.";
> = 0.90;

uniform float PixelOriginAlignment <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 1.00;
    ui_step = 0.01;
    ui_category = "Dot matrix";
    ui_label = "Cell origin alignment";
    ui_tooltip = "0 centres the LCD element. 1 anchors it to the top-left, placing the exposed reflector gap on the right and bottom as seen in the matched RetroArch capture.";
> = 1.00;

uniform float BaselineAlpha <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 0.40;
    ui_step = 0.005;
    ui_category = "Dot matrix";
    ui_label = "Base pixel transparency";
    ui_tooltip = "RetroArch reference default: 0.10";
> = 0.10;

uniform float AdjacentBlend <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 0.50;
    ui_step = 0.005;
    ui_category = "Dot matrix";
    ui_label = "Gap blending";
    ui_tooltip = "Direct Pixel Perfect gap opacity from the two neighbouring source cells. RetroArch reference: 0.1755; ReShade step: 0.175.";
> = 0.175;

uniform float PixelPerfectCornerSuppression <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 1.00;
    ui_step = 0.01;
    ui_category = "Dot matrix";
    ui_label = "Pixel Perfect corner suppression";
    ui_tooltip = "Prevents the one-pixel horizontal and vertical gaps from double-darkening their intersection.";
> = 1.00;

uniform float GapRecognitionThreshold <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 0.15;
    ui_step = 0.005;
    ui_category = "Dot matrix";
    ui_label = "Gap recognition threshold";
    ui_tooltip = "Treats the tiny non-zero sigmoid fringe as an inter-cell gap, allowing the adjacent-cell blend to engage.";
> = 0.050;

uniform float GapCornerSuppression <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 1.00;
    ui_step = 0.05;
    ui_category = "Dot matrix";
    ui_label = "Gap-corner suppression";
    ui_tooltip = "Prevents the right/bottom gap intersection from receiving two full adjacent-cell contributions. RetroArch leaves this corner close to the exposed reflector.";
> = 0.80;

// -----------------------------------------------------------------------------
// Reflective panel and compositing
// -----------------------------------------------------------------------------

uniform float3 ReflectorColour <
    ui_type = "color";
    ui_category = "Reflective panel";
    ui_label = "Reflector colour";
> = float3(0.627, 0.667, 0.024); // RetroArch DMG background #A0AA06

uniform float3 InkColour <
    ui_type = "color";
    ui_category = "Reflective panel";
    ui_label = "LCD ink colour";
> = float3(0.0588235, 0.2705882, 0.0117647); // RGB 15, 69, 3

uniform float BackgroundSmoothing <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 1.00;
    ui_step = 0.01;
    ui_category = "Reflective panel";
    ui_label = "Background texture smoothing";
    ui_tooltip = "RetroArch reference default: 0.75";
> = 0.75;

uniform float BackgroundTextureStrength <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 1.25;
    ui_step = 0.05;
    ui_category = "Reflective panel";
    ui_label = "Background texture strength";
    ui_tooltip = "Scales only the contrast of DMG_background.png around its measured mean, preserving the calibrated average reflector level. 1.00 restores the original full background relief; 0.00 is a flat reflector at the same mean level.";
> = 0.25;

// -----------------------------------------------------------------------------
// Fixed panel material
// -----------------------------------------------------------------------------

uniform float PanelMaterialStrength <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 2.00;
    ui_step = 0.05;
    ui_category = "Panel material";
    ui_label = "Panel material strength";
    ui_tooltip = "Scales the calibrated fixed panel-space carrier and its restrained optical nonuniformity. 1.50 is the accuracy default; 0.00 disables the added panel material.";
> = 1.50;

// Locked ratios established through isolated and combined calibration.
#define DMG_PANEL_REFLECTOR_VARIATION       0.0000
#define DMG_PANEL_CRYSTALLINE_VARIATION     0.0200
#define DMG_PANEL_CRYSTALLINE_UNDER_INK     1.0000
#define DMG_PANEL_ENVELOPE_INFLUENCE        0.0000
#define DMG_PANEL_DIFFUSION_VARIATION       0.3000
#define DMG_PANEL_DIFFUSION_UNDER_INK       1.0000
#define DMG_PANEL_GAP_VARIATION             0.0600

uniform float ScreenLight <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 2.00;
    ui_step = 0.01;
    ui_category = "Reflective panel";
    ui_label = "Screen light";
> = 0.80;

uniform float PanelContrast <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 1.20;
    ui_step = 0.01;
    ui_category = "Reflective panel";
    ui_label = "Contrast";
> = 0.80;

uniform float PixelOpacity <
    ui_type = "slider";
    ui_min = 0.01;
    ui_max = 1.00;
    ui_step = 0.01;
    ui_category = "Reflective panel";
    ui_label = "Pixel opacity";
> = 1.00;

// -----------------------------------------------------------------------------
// Directional drop shadow
// -----------------------------------------------------------------------------

uniform bool EnableCellShadow <
    ui_category = "Drop shadow";
    ui_label = "Enable drop shadow";
> = true;

uniform float3 ShadowColour <
    ui_type = "color";
    ui_category = "Drop shadow";
    ui_label = "Shadow colour";
    ui_tooltip = "Independent optical shadow tint. This leaves the locked foreground LCD ink colour unchanged.";
> = float3(0.1960784, 0.2313725, 0.0117647); // RGB 50, 59, 3

uniform float ShadowOpacity <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 1.00;
    ui_step = 0.01;
    ui_category = "Drop shadow";
    ui_label = "Shadow opacity";
    ui_tooltip = "Calibrated effective ReShade value for the RetroArch Drop Shadows On reference.";
> = 0.83;

uniform float ShadowOffsetX <
    ui_type = "slider";
    ui_min = -12.00;
    ui_max = 12.00;
    ui_step = 0.10;
    ui_category = "Drop shadow";
    ui_label = "Shadow offset X";
    ui_units = "output px";
    ui_tooltip = "At 2400x2160, RetroArch's nominal 1.0 offset becomes about 4.1 output pixels.";
> = 4.10;

uniform float ShadowOffsetY <
    ui_type = "slider";
    ui_min = -12.00;
    ui_max = 12.00;
    ui_step = 0.10;
    ui_category = "Drop shadow";
    ui_label = "Shadow offset Y";
    ui_units = "output px";
> = 4.10;

uniform float ShadowBlurScale <
    ui_type = "slider";
    ui_min = 0.50;
    ui_max = 1.75;
    ui_step = 0.05;
    ui_category = "Drop shadow";
    ui_label = "Gaussian blur scale";
    ui_tooltip = "1.00 reproduces the reference shader's sigma-4, +/-4-pixel blur.";
> = 1.00;

uniform float ShadowBaselineBoost <
    ui_type = "slider";
    ui_min = 0.50;
    ui_max = 2.00;
    ui_step = 0.01;
    ui_category = "Drop shadow";
    ui_label = "Shadow baseline strength";
    ui_tooltip = "Raises the shadow cast by nominally inactive LCD cells without changing the visible no-shadow baseline.";
> = 1.17;

uniform float ShadowForegroundShielding <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 1.00;
    ui_step = 0.01;
    ui_category = "Drop shadow";
    ui_label = "Foreground shadow shielding";
    ui_tooltip = "Lets opaque LCD elements hide more of the reflector shadow beneath them while preserving strong shadow in the gaps.";
> = 0.50;

uniform float ShadowShieldingExponent <
    ui_type = "slider";
    ui_min = 0.50;
    ui_max = 5.00;
    ui_step = 0.05;
    ui_category = "Drop shadow";
    ui_label = "Shielding selectivity";
    ui_tooltip = "Higher values concentrate shielding in the fully activated cell interiors and leave semi-transparent gaps largely unaffected.";
> = 2.50;

// -----------------------------------------------------------------------------
// LCD response
// -----------------------------------------------------------------------------

uniform bool EnablePersistence <
    ui_category = "LCD response";
    ui_label = "Enable response persistence";
    ui_tooltip = "Models the characteristic slow response of the original DMG LCD. Enabled for the accuracy profile.";
> = true;

uniform float ResponseTime <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 0.777;
    ui_step = 0.011;
    ui_category = "LCD response";
    ui_label = "Latency";
    ui_tooltip = "Accuracy default: 0.33. Real DMG response varied with panel, temperature, age, and operating conditions.";
> = 0.33;

// -----------------------------------------------------------------------------
// External texture
// -----------------------------------------------------------------------------

texture2D DMGBackground <
    source = "DMG_background.png";
>
{
    Width = 1000;
    Height = 1000;
    Format = RGBA8;
};

sampler2D SamplerBackground
{
    Texture = DMGBackground;
    AddressU = CLAMP;
    AddressV = CLAMP;
    MagFilter = LINEAR;
    MinFilter = LINEAR;
    MipFilter = LINEAR;
};

texture2D DMGPanelMaterial <
    source = "DMG_panel_material.png";
>
{
    Width = 1000;
    Height = 1000;
    Format = RGBA8;
};

sampler2D SamplerPanelMaterial
{
    Texture = DMGPanelMaterial;
    AddressU = CLAMP;
    AddressV = CLAMP;
    MagFilter = LINEAR;
    MinFilter = LINEAR;
    MipFilter = LINEAR;
};

// -----------------------------------------------------------------------------
// History and full-resolution processing textures
// -----------------------------------------------------------------------------

texture2D History1 { Width = 160; Height = 144; Format = R16F; };
texture2D History2 { Width = 160; Height = 144; Format = R16F; };
texture2D History3 { Width = 160; Height = 144; Format = R16F; };
texture2D History4 { Width = 160; Height = 144; Format = R16F; };
texture2D History5 { Width = 160; Height = 144; Format = R16F; };
texture2D History6 { Width = 160; Height = 144; Format = R16F; };
texture2D History7 { Width = 160; Height = 144; Format = R16F; };
texture2D History8 { Width = 160; Height = 144; Format = R16F; };
texture2D TemporalActivation { Width = 160; Height = 144; Format = R16F; };

texture2D ForegroundAlpha { Width = BUFFER_WIDTH; Height = BUFFER_HEIGHT; Format = R16F; };
texture2D BlendedAlpha    { Width = BUFFER_WIDTH; Height = BUFFER_HEIGHT; Format = R16F; };
texture2D ShadowBlurH     { Width = BUFFER_WIDTH; Height = BUFFER_HEIGHT; Format = R16F; };
texture2D ShadowBlurV     { Width = BUFFER_WIDTH; Height = BUFFER_HEIGHT; Format = R16F; };

sampler2D SamplerHistory1 { Texture = History1; AddressU = CLAMP; AddressV = CLAMP; MagFilter = POINT; MinFilter = POINT; MipFilter = POINT; };
sampler2D SamplerHistory2 { Texture = History2; AddressU = CLAMP; AddressV = CLAMP; MagFilter = POINT; MinFilter = POINT; MipFilter = POINT; };
sampler2D SamplerHistory3 { Texture = History3; AddressU = CLAMP; AddressV = CLAMP; MagFilter = POINT; MinFilter = POINT; MipFilter = POINT; };
sampler2D SamplerHistory4 { Texture = History4; AddressU = CLAMP; AddressV = CLAMP; MagFilter = POINT; MinFilter = POINT; MipFilter = POINT; };
sampler2D SamplerHistory5 { Texture = History5; AddressU = CLAMP; AddressV = CLAMP; MagFilter = POINT; MinFilter = POINT; MipFilter = POINT; };
sampler2D SamplerHistory6 { Texture = History6; AddressU = CLAMP; AddressV = CLAMP; MagFilter = POINT; MinFilter = POINT; MipFilter = POINT; };
sampler2D SamplerHistory7 { Texture = History7; AddressU = CLAMP; AddressV = CLAMP; MagFilter = POINT; MinFilter = POINT; MipFilter = POINT; };
sampler2D SamplerHistory8 { Texture = History8; AddressU = CLAMP; AddressV = CLAMP; MagFilter = POINT; MinFilter = POINT; MipFilter = POINT; };
sampler2D SamplerTemporal { Texture = TemporalActivation; AddressU = CLAMP; AddressV = CLAMP; MagFilter = POINT; MinFilter = POINT; MipFilter = POINT; };

sampler2D SamplerForeground { Texture = ForegroundAlpha; AddressU = CLAMP; AddressV = CLAMP; MagFilter = POINT; MinFilter = POINT; MipFilter = POINT; };
sampler2D SamplerBlended    { Texture = BlendedAlpha; AddressU = CLAMP; AddressV = CLAMP; MagFilter = POINT; MinFilter = POINT; MipFilter = POINT; };
sampler2D SamplerBlurH      { Texture = ShadowBlurH; AddressU = CLAMP; AddressV = CLAMP; MagFilter = POINT; MinFilter = POINT; MipFilter = POINT; };
sampler2D SamplerBlurV      { Texture = ShadowBlurV; AddressU = CLAMP; AddressV = CLAMP; MagFilter = LINEAR; MinFilter = LINEAR; MipFilter = POINT; };

// -----------------------------------------------------------------------------
// Shared helpers
// -----------------------------------------------------------------------------

float2 GetViewportSize()
{
    const float screenAspect = BUFFER_WIDTH * BUFFER_RCP_HEIGHT;
    const float sourceAspect = SourceWidth / SourceHeight;

    float2 viewportSize = float2(1.0, 1.0);
    if (screenAspect > sourceAspect)
        viewportSize.x = sourceAspect / screenAspect;
    else
        viewportSize.y = screenAspect / sourceAspect;

    return viewportSize;
}

float2 GetViewportOrigin()
{
    return (1.0 - GetViewportSize()) * 0.5;
}

bool InsideViewport(float2 uv)
{
    const float2 viewportSize = GetViewportSize();
    const float2 viewportOrigin = (1.0 - viewportSize) * 0.5;

    return uv.x >= viewportOrigin.x &&
           uv.y >= viewportOrigin.y &&
           uv.x <  viewportOrigin.x + viewportSize.x &&
           uv.y <  viewportOrigin.y + viewportSize.y;
}

float SampleInputLumaAtSourceUV(float2 sourceUV)
{
    const float2 viewportSize = GetViewportSize();
    const float2 viewportOrigin = (1.0 - viewportSize) * 0.5;
    const float2 screenUV = viewportOrigin + sourceUV * viewportSize;
    const float3 rgb = tex2D(ReShade::BackBuffer, screenUV).rgb;
    return dot(rgb, float3(0.2126, 0.7152, 0.0722));
}

float LumaToActivation(float luma)
{
    const float span = max(InputWhite - InputBlack, 0.001);
    const float normalized = saturate((luma - InputBlack) / span);
    return pow(saturate(1.0 - normalized), max(InputGamma, 0.001));
}

float4 CopyRed(sampler2D sourceSampler, float2 uv)
{
    const float value = tex2D(sourceSampler, uv).r;
    return float4(value, value, value, 1.0);
}


float3 SamplePanelMaterialFieldRaw(float2 contentUV)
{
    return tex2D(
        SamplerPanelMaterial,
        saturate(contentUV)).rgb * 2.0 - 1.0;
}

float3 SamplePanelMaterialField(float2 contentUV)
{
    return SamplePanelMaterialFieldRaw(contentUV)
        * PanelMaterialStrength;
}

float2 GetPanelCellCentreUV(float2 contentUV)
{
    const float2 sourceSize = float2(SourceWidth, SourceHeight);
    const float2 cell = clamp(
        floor(saturate(contentUV) * sourceSize),
        float2(0.0, 0.0),
        sourceSize - 1.0);
    return (cell + 0.5) / sourceSize;
}

float3 SamplePanelMaterialCellField(float2 contentUV)
{
    return SamplePanelMaterialField(GetPanelCellCentreUV(contentUV));
}

float GetLocalAdjacentBlend(float2 contentUV)
{
    const float opticalField =
        SamplePanelMaterialCellField(contentUV).b;
    const float variedBlend =
        AdjacentBlend
        * (1.0 + opticalField * DMG_PANEL_GAP_VARIATION);

    return clamp(
        variedBlend,
        AdjacentBlend * 0.70,
        AdjacentBlend * 1.30);
}

// -----------------------------------------------------------------------------
// 160x144 source capture and seven-frame response
// -----------------------------------------------------------------------------

float4 PS_Shift8(float4 pos : SV_Position, float2 uv : TEXCOORD) : SV_Target { return CopyRed(SamplerHistory7, uv); }
float4 PS_Shift7(float4 pos : SV_Position, float2 uv : TEXCOORD) : SV_Target { return CopyRed(SamplerHistory6, uv); }
float4 PS_Shift6(float4 pos : SV_Position, float2 uv : TEXCOORD) : SV_Target { return CopyRed(SamplerHistory5, uv); }
float4 PS_Shift5(float4 pos : SV_Position, float2 uv : TEXCOORD) : SV_Target { return CopyRed(SamplerHistory4, uv); }
float4 PS_Shift4(float4 pos : SV_Position, float2 uv : TEXCOORD) : SV_Target { return CopyRed(SamplerHistory3, uv); }
float4 PS_Shift3(float4 pos : SV_Position, float2 uv : TEXCOORD) : SV_Target { return CopyRed(SamplerHistory2, uv); }
float4 PS_Shift2(float4 pos : SV_Position, float2 uv : TEXCOORD) : SV_Target { return CopyRed(SamplerHistory1, uv); }

float4 PS_CaptureCurrent(float4 pos : SV_Position, float2 uv : TEXCOORD) : SV_Target
{
    const float2 sourceSize = float2(160.0, 144.0);
    const float2 sourceUV = (floor(uv * sourceSize) + 0.5) / sourceSize;
    const float activation = LumaToActivation(SampleInputLumaAtSourceUV(sourceUV));
    return float4(activation, activation, activation, 1.0);
}

float4 PS_Temporal(float4 pos : SV_Position, float2 uv : TEXCOORD) : SV_Target
{
    float activation = tex2D(SamplerHistory1, uv).r;

    if (EnablePersistence)
    {
        const float r1 = ResponseTime;
        const float r2 = r1 * r1;
        const float r3 = r2 * r1;
        const float r4 = r3 * r1;
        const float r5 = r4 * r1;
        const float r6 = r5 * r1;
        const float r7 = r6 * r1;

        activation += (tex2D(SamplerHistory2, uv).r - activation) * r1;
        activation += (tex2D(SamplerHistory3, uv).r - activation) * r2;
        activation += (tex2D(SamplerHistory4, uv).r - activation) * r3;
        activation += (tex2D(SamplerHistory5, uv).r - activation) * r4;
        activation += (tex2D(SamplerHistory6, uv).r - activation) * r5;
        activation += (tex2D(SamplerHistory7, uv).r - activation) * r6;
        activation += (tex2D(SamplerHistory8, uv).r - activation) * r7;
    }

    activation = saturate(activation);
    return float4(activation, activation, activation, 1.0);
}

// -----------------------------------------------------------------------------
// Reference-style foreground element
// -----------------------------------------------------------------------------

float IntersectLineSegment(
    float pixelStart,
    float pixelEnd,
    float dotStart,
    float dotEnd)
{
    const float overlapStart = max(pixelStart, dotStart);
    const float overlapEnd = min(pixelEnd, dotEnd);
    return max(overlapEnd - overlapStart, 0.0);
}

float MainPixelMask(float2 localCellUV, float2 viewportPixels)
{
    const float2 pixelsPerCell =
        viewportPixels / float2(SourceWidth, SourceHeight);

    if (PixelPerfectCells)
    {
        // RetroArch's Pixel Perfect/integer path is binary: one exact output
        // pixel is reserved as the inter-cell gap. At the present 15x scale,
        // this produces a 14x14 active LCD element plus one right/bottom gap.
        const float2 pixelInCell = floor(
            localCellUV * pixelsPerCell);
        const float2 activeExtent = max(
            floor(pixelsPerCell) - PixelPerfectGapPixels,
            float2(0.0, 0.0));

        return (pixelInCell.x < activeExtent.x &&
                pixelInCell.y < activeExtent.y)
            ? 1.0
            : 0.0;
    }

    const float2 footprint = 1.0 / max(pixelsPerCell, float2(1.0, 1.0));
    const float2 halfFootprint = 0.5 * footprint;

    const float2 pixelStart = localCellUV - halfFootprint;
    const float2 pixelEnd = localCellUV + halfFootprint;

    const float centredStart = 0.5 - 0.5 * PixelSize;
    const float alignedStart = lerp(
        centredStart,
        0.0,
        PixelOriginAlignment);
    const float dotStart = alignedStart;
    const float dotEnd = alignedStart + PixelSize;

    const float xCoverage =
        IntersectLineSegment(pixelStart.x, pixelEnd.x, dotStart, dotEnd)
        / max(footprint.x, 0.000001);

    const float yCoverage =
        IntersectLineSegment(pixelStart.y, pixelEnd.y, dotStart, dotEnd)
        / max(footprint.y, 0.000001);

    const float linearCoverage = xCoverage * yCoverage;

    const float sigmoidStrength = 10.0 / max(PixelSoftness, 0.001);
    const float xSharp =
        1.0 / (1.0 + exp(-sigmoidStrength * (xCoverage - 0.5)));
    const float ySharp =
        1.0 / (1.0 + exp(-sigmoidStrength * (yCoverage - 0.5)));
    const float sharpenedCoverage = xSharp * ySharp;

    return saturate(lerp(
        linearCoverage,
        sharpenedCoverage,
        PixelEdgeSharpness));
}

float SampleOpticalAlpha(float2 sourceCell)
{
    const float2 sourceSize = float2(SourceWidth, SourceHeight);
    const float2 clampedCell = clamp(
        sourceCell,
        float2(0.0, 0.0),
        sourceSize - 1.0);
    const float2 sourceUV = (clampedCell + 0.5) / sourceSize;
    const float activation = tex2D(SamplerTemporal, sourceUV).r;
    return saturate(activation + BaselineAlpha);
}

float4 PS_BuildForeground(float4 pos : SV_Position, float2 texcoord : TEXCOORD) : SV_Target
{
    if (!InsideViewport(texcoord))
        return float4(0.0, 0.0, 0.0, 1.0);

    const float2 viewportSize = GetViewportSize();
    const float2 viewportOrigin = (1.0 - viewportSize) * 0.5;
    const float2 contentUV = (texcoord - viewportOrigin) / viewportSize;

    const float2 sourceSize = float2(SourceWidth, SourceHeight);
    const float2 sourcePosition = contentUV * sourceSize;
    const float2 sourceCell = floor(sourcePosition);
    const float2 localCellUV = frac(sourcePosition);
    const float currentAlpha = SampleOpticalAlpha(sourceCell);

    const float2 viewportPixels =
        viewportSize * float2(BUFFER_WIDTH, BUFFER_HEIGHT);

    if (PixelPerfectCells)
    {
        const float2 pixelsPerCell = viewportPixels / sourceSize;
        const float2 pixelInCell = floor(localCellUV * pixelsPerCell);
        const float2 activeExtent = max(
            floor(pixelsPerCell) - PixelPerfectGapPixels,
            float2(0.0, 0.0));

        const bool verticalGap = pixelInCell.x >= activeExtent.x;
        const bool horizontalGap = pixelInCell.y >= activeExtent.y;

        float alpha;

        if (!verticalGap && !horizontalGap)
        {
            // Exact 14 x 14 active LCD element at the present 15x scale.
            alpha = currentAlpha;
        }
        else if (verticalGap && !horizontalGap)
        {
            // The one-pixel vertical gap lies between this source cell and the
            // source cell immediately to its right.
            const float rightAlpha =
                SampleOpticalAlpha(sourceCell + float2(1.0, 0.0));
            const float localAdjacentBlend =
                GetLocalAdjacentBlend(contentUV);
            alpha = saturate(
                localAdjacentBlend * (currentAlpha + rightAlpha));
        }
        else if (!verticalGap && horizontalGap)
        {
            // The one-pixel horizontal gap lies between this source cell and
            // the source cell immediately below it.
            const float lowerAlpha =
                SampleOpticalAlpha(sourceCell + float2(0.0, 1.0));
            const float localAdjacentBlend =
                GetLocalAdjacentBlend(contentUV);
            alpha = saturate(
                localAdjacentBlend * (currentAlpha + lowerAlpha));
        }
        else
        {
            // At the lower-right intersection, neither pair of LCD elements
            // crosses this output pixel. It remains exposed reflector.
            alpha = 0.0;
        }

        return float4(alpha, alpha, alpha, 1.0);
    }

    const float mask = MainPixelMask(localCellUV, viewportPixels);
    const float alpha = currentAlpha * mask;
    return float4(alpha, alpha, alpha, 1.0);
}

float4 PS_BlendAdjacent(float4 pos : SV_Position, float2 texcoord : TEXCOORD) : SV_Target
{
    const float centre = tex2D(SamplerForeground, texcoord).r;

    if (PixelPerfectCells)
        return float4(centre, centre, centre, 1.0);

    const float2 texel =
        float2(BUFFER_RCP_WIDTH, BUFFER_RCP_HEIGHT);
    const float up = tex2D(SamplerForeground, texcoord - float2(0.0, texel.y)).r;
    const float down = tex2D(SamplerForeground, texcoord + float2(0.0, texel.y)).r;
    const float left = tex2D(SamplerForeground, texcoord - float2(texel.x, 0.0)).r;
    const float right = tex2D(SamplerForeground, texcoord + float2(texel.x, 0.0)).r;

    float gapModifier;

    if (PixelPerfectCells)
    {
        // The integer foreground path creates exact zero-alpha gap pixels.
        gapModifier = (centre <= 0.000001) ? 1.0 : 0.0;

        // In ReShade's full-resolution pass, the horizontal and vertical
        // one-pixel gaps otherwise combine too strongly at their intersection.
        // Identify that single output pixel directly from the 15x15 cell phase.
        const float2 viewportSize = GetViewportSize();
        const float2 viewportOrigin = (1.0 - viewportSize) * 0.5;
        const float2 contentUV = (texcoord - viewportOrigin) / viewportSize;
        const float2 pixelsPerCell =
            (viewportSize * float2(BUFFER_WIDTH, BUFFER_HEIGHT))
            / float2(SourceWidth, SourceHeight);
        const float2 pixelInCell = floor(
            frac(contentUV * float2(SourceWidth, SourceHeight))
            * pixelsPerCell);
        const float2 activeExtent = max(
            floor(pixelsPerCell) - PixelPerfectGapPixels,
            float2(0.0, 0.0));

        const float isVerticalGap =
            (pixelInCell.x >= activeExtent.x) ? 1.0 : 0.0;
        const float isHorizontalGap =
            (pixelInCell.y >= activeExtent.y) ? 1.0 : 0.0;
        const float isGapCorner =
            isVerticalGap * isHorizontalGap;

        gapModifier *=
            1.0 - isGapCorner * PixelPerfectCornerSuppression;
    }
    else
    {
        // Fallback for fractional/fullscreen geometry, where the sigmoid mask
        // leaves a small non-zero fringe.
        const float lowerThreshold = GapRecognitionThreshold * 0.50;
        gapModifier = 1.0 - smoothstep(
            lowerThreshold,
            max(GapRecognitionThreshold, lowerThreshold + 0.0001),
            centre);

        const float2 viewportSize = GetViewportSize();
        const float2 viewportOrigin = (1.0 - viewportSize) * 0.5;
        const float2 contentUV = (texcoord - viewportOrigin) / viewportSize;
        const float2 localCellUV = frac(
            contentUV * float2(SourceWidth, SourceHeight));

        const float centredStart = 0.5 - 0.5 * PixelSize;
        const float dotStart = lerp(
            centredStart,
            0.0,
            PixelOriginAlignment);
        const float dotEnd = dotStart + PixelSize;

        const float xOutside = max(
            1.0 - step(dotStart, localCellUV.x),
            step(dotEnd, localCellUV.x));
        const float yOutside = max(
            1.0 - step(dotStart, localCellUV.y),
            step(dotEnd, localCellUV.y));
        const float gapCorner = saturate(xOutside * yOutside);

        gapModifier *= 1.0 - gapCorner * GapCornerSuppression;
    }

    const float2 viewportSizeForMaterial = GetViewportSize();
    const float2 viewportOriginForMaterial =
        (1.0 - viewportSizeForMaterial) * 0.5;
    const float2 contentUVForMaterial =
        (texcoord - viewportOriginForMaterial)
        / viewportSizeForMaterial;
    const float localAdjacentBlend =
        GetLocalAdjacentBlend(contentUVForMaterial);

    float alpha = centre;
    alpha -= ((centre - up) +
              (centre - down) +
              (centre - left) +
              (centre - right))
             * localAdjacentBlend * gapModifier;

    alpha = saturate(alpha);
    return float4(alpha, alpha, alpha, 1.0);
}

// -----------------------------------------------------------------------------
// Exact reference Gaussian shadow blur: sigma 4, offsets 0..4
// -----------------------------------------------------------------------------

float4 PS_BlurHorizontal(float4 pos : SV_Position, float2 texcoord : TEXCOORD) : SV_Target
{
    const float2 texel =
        float2(BUFFER_RCP_WIDTH, BUFFER_RCP_HEIGHT);
    const float stepX = ShadowBlurScale * texel.x;

    float alpha =
        tex2D(SamplerBlended, texcoord).r
        * 0.13465834124289954;

    alpha += tex2D(SamplerBlended, texcoord + float2(1.0 * stepX, 0.0)).r * 0.13051534237555914;
    alpha += tex2D(SamplerBlended, texcoord - float2(1.0 * stepX, 0.0)).r * 0.13051534237555914;

    alpha += tex2D(SamplerBlended, texcoord + float2(2.0 * stepX, 0.0)).r * 0.11883557904592230;
    alpha += tex2D(SamplerBlended, texcoord - float2(2.0 * stepX, 0.0)).r * 0.11883557904592230;

    alpha += tex2D(SamplerBlended, texcoord + float2(3.0 * stepX, 0.0)).r * 0.10164546793794160;
    alpha += tex2D(SamplerBlended, texcoord - float2(3.0 * stepX, 0.0)).r * 0.10164546793794160;

    alpha += tex2D(SamplerBlended, texcoord + float2(4.0 * stepX, 0.0)).r * 0.08167444001912719;
    alpha += tex2D(SamplerBlended, texcoord - float2(4.0 * stepX, 0.0)).r * 0.08167444001912719;

    return float4(alpha, alpha, alpha, 1.0);
}

float4 PS_BlurVertical(float4 pos : SV_Position, float2 texcoord : TEXCOORD) : SV_Target
{
    const float2 texel =
        float2(BUFFER_RCP_WIDTH, BUFFER_RCP_HEIGHT);
    const float stepY = ShadowBlurScale * texel.y;

    float alpha =
        tex2D(SamplerBlurH, texcoord).r
        * 0.13465834124289954;

    alpha += tex2D(SamplerBlurH, texcoord + float2(0.0, 1.0 * stepY)).r * 0.13051534237555914;
    alpha += tex2D(SamplerBlurH, texcoord - float2(0.0, 1.0 * stepY)).r * 0.13051534237555914;

    alpha += tex2D(SamplerBlurH, texcoord + float2(0.0, 2.0 * stepY)).r * 0.11883557904592230;
    alpha += tex2D(SamplerBlurH, texcoord - float2(0.0, 2.0 * stepY)).r * 0.11883557904592230;

    alpha += tex2D(SamplerBlurH, texcoord + float2(0.0, 3.0 * stepY)).r * 0.10164546793794160;
    alpha += tex2D(SamplerBlurH, texcoord - float2(0.0, 3.0 * stepY)).r * 0.10164546793794160;

    alpha += tex2D(SamplerBlurH, texcoord + float2(0.0, 4.0 * stepY)).r * 0.08167444001912719;
    alpha += tex2D(SamplerBlurH, texcoord - float2(0.0, 4.0 * stepY)).r * 0.08167444001912719;

    return float4(alpha, alpha, alpha, 1.0);
}

// -----------------------------------------------------------------------------
// Reflective background and final compositing
// -----------------------------------------------------------------------------

float3 BuildReflector(float2 contentUV, float foregroundAlpha)
{
    float backgroundLevel =
        tex2D(SamplerBackground, contentUV).r;

    // DMG_background.png has a measured linear sample mean of approximately
    // 123.831 / 255 = 0.485612. Scale its visible relief around that mean so
    // texture strength can be reduced without changing the calibrated average
    // reflector level or introducing a global brightness shift.
    const float backgroundTextureMean = 0.485612;
    backgroundLevel =
        lerp(
            backgroundTextureMean,
            backgroundLevel,
            BackgroundTextureStrength);

    const float3 panelField =
        SamplePanelMaterialField(contentUV);
    const float3 cellField =
        SamplePanelMaterialCellField(contentUV);

    // R is only a weak low-frequency reflector envelope. It is strongest in
    // exposed reflector and intentionally restrained beneath LCD material.
    const float broadVisibility =
        lerp(1.0, 0.25, saturate(foregroundAlpha));
    backgroundLevel +=
        panelField.r
        * DMG_PANEL_REFLECTOR_VARIATION
        * broadVisibility;

    // B varies residual reflector texture coherently by 160x144 source cell.
    // This changes how equivalent cells integrate optically without moving or
    // deforming the exact matrix geometry.
    const float diffusionVisibility =
        lerp(
            1.0,
            DMG_PANEL_DIFFUSION_UNDER_INK,
            saturate(foregroundAlpha));
    const float residualTexture =
        max(1.0 - BackgroundSmoothing, 0.0);
    const float localResidualTexture =
        max(
            residualTexture
            * (1.0
               + cellField.b
                 * DMG_PANEL_DIFFUSION_VARIATION
                 * diffusionVisibility),
            0.0);
    const float localSmoothing =
        saturate(1.0 - localResidualTexture);

    const float bgTest =
        (foregroundAlpha > 0.0) ? 1.0 : 0.0;
    backgroundLevel -=
        (backgroundLevel - 0.5)
        * localSmoothing
        * bgTest;

    return saturate(
        ReflectorColour
        + (backgroundLevel * 2.0 - 1.0));
}

float4 PS_Final(float4 pos : SV_Position, float2 texcoord : TEXCOORD) : SV_Target
{
    if (!InsideViewport(texcoord))
        return tex2D(ReShade::BackBuffer, texcoord);

    const float2 viewportSize = GetViewportSize();
    const float2 viewportOrigin = (1.0 - viewportSize) * 0.5;
    const float2 contentUV =
        (texcoord - viewportOrigin) / viewportSize;

    const float foregroundAlpha =
        tex2D(SamplerBlended, texcoord).r;

    const float2 offsetUV =
        float2(
            ShadowOffsetX * BUFFER_RCP_WIDTH,
            ShadowOffsetY * BUFFER_RCP_HEIGHT);

    const float2 minUV = viewportOrigin;
    const float2 maxUV =
        viewportOrigin + viewportSize
        - float2(BUFFER_RCP_WIDTH, BUFFER_RCP_HEIGHT);

    const float2 shadowUV =
        clamp(texcoord - offsetUV, minUV, maxUV);

    const float blurredShadow =
        EnableCellShadow
        ? tex2D(SamplerBlurV, shadowUV).r
        : 0.0;

    float3 background =
        BuildReflector(contentUV, foregroundAlpha);

    // The matched comparison showed that RetroArch's optical shadow is stronger
    // in exposed reflector/gap regions, but more thoroughly hidden beneath the
    // fully activated LCD element. A small baseline lift also strengthens the
    // shadow cast by nominally inactive cells without altering the no-shadow
    // image.
    const float shadowSignal =
        saturate(
            blurredShadow
            + BaselineAlpha * (ShadowBaselineBoost - 1.0));

    const float shielding =
        saturate(
            1.0
            - ShadowForegroundShielding
              * pow(
                    saturate(foregroundAlpha),
                    ShadowShieldingExponent));

    const float shadowAlpha =
        saturate(
            shadowSignal
            * PanelContrast
            * ShadowOpacity
            * shielding);

    float3 colour =
        lerp(background, ShadowColour, shadowAlpha);

    const float foregroundBlend =
        saturate(
            foregroundAlpha
            * PanelContrast
            * PixelOpacity);

    colour =
        InkColour * foregroundBlend
        + colour * max(
            ScreenLight - foregroundBlend,
            0.0);

    // The dense, panel-wide carrier is applied after foreground
    // compositing so a controlled fraction remains visible over LCD ink,
    // matching the reference photographs more closely than a reflector-only
    // perturbation. R merely varies its prominence gently across the panel.
    const float3 panelField =
        SamplePanelMaterialField(contentUV);
    const float carrierEnvelope = max(
        0.0,
        1.0
        + panelField.r
          * DMG_PANEL_ENVELOPE_INFLUENCE);
    const float carrierVisibility =
        lerp(
            1.0,
            DMG_PANEL_CRYSTALLINE_UNDER_INK,
            foregroundBlend);
    const float carrierGain = max(
        0.0,
        1.0
        + panelField.g
          * DMG_PANEL_CRYSTALLINE_VARIATION
          * carrierEnvelope
          * carrierVisibility);
    colour *= carrierGain;

    return float4(saturate(colour), 1.0);
}

// -----------------------------------------------------------------------------
// Technique
// -----------------------------------------------------------------------------

technique DMG_Reflective_LCD_Accuracy
<
    ui_tooltip =
        "Accuracy-oriented simulation of the original DMG reflective LCD, including calibrated panel material and response persistence.";
>
{
    pass ShiftHistory8
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_Shift8;
        RenderTarget = History8;
    }
    pass ShiftHistory7
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_Shift7;
        RenderTarget = History7;
    }
    pass ShiftHistory6
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_Shift6;
        RenderTarget = History6;
    }
    pass ShiftHistory5
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_Shift5;
        RenderTarget = History5;
    }
    pass ShiftHistory4
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_Shift4;
        RenderTarget = History4;
    }
    pass ShiftHistory3
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_Shift3;
        RenderTarget = History3;
    }
    pass ShiftHistory2
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_Shift2;
        RenderTarget = History2;
    }
    pass CaptureCurrent
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_CaptureCurrent;
        RenderTarget = History1;
    }
    pass BuildTemporalResponse
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_Temporal;
        RenderTarget = TemporalActivation;
    }
    pass BuildForegroundCells
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_BuildForeground;
        RenderTarget = ForegroundAlpha;
    }
    pass BlendOnlyCellGaps
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_BlendAdjacent;
        RenderTarget = BlendedAlpha;
    }
    pass GaussianShadowHorizontal
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_BlurHorizontal;
        RenderTarget = ShadowBlurH;
    }
    pass GaussianShadowVertical
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_BlurVertical;
        RenderTarget = ShadowBlurV;
    }
    pass CompositeReflectiveLCD
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_Final;
    }
}
