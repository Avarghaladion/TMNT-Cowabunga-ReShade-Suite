/*
    GBC_Reflective_LCD_v2_0_1_Accuracy.fx

    Accuracy-oriented ReShade simulation of the original Nintendo Game Boy
    Color reflective LCD, calibrated for TMNT: The Cowabunga Collection at
    4096x2160 output.

    Final model:
      1. Exact centred 160x144 logical source capture
      2. Gambatte Accurate GBC colour correction
      3. Native 5-bit GBC palette precision
      4. Authentic GBC notched RGB subpixel geometry
      5. Fixed, restrained panel-material nonuniformity
      6. Perceptual matrix-prominence compensation for large 4K presentation
      7. One-frame LCD response / interframe blending
      8. Side artwork remains untouched

    Final accuracy calibration:
      Colour correction strength:        1.00
      Frontlight position:               0.50
      Geometry brightness:               0.60
      Anti-banding smoothing:            0.30
      Matrix prominence:                 0.14
      Perceptual target gain:            1.20
      Panel material strength:           4.00
      Panel material base amplitude:     0.060
      LCD latency / interframe blend:    0.333

    The strict macro/reference presentation remains available by setting:
      Matrix prominence:                 1.00

    Recommended game settings:
      Cowabunga GBC colour mode:         On
      Cowabunga LCD filter:              Off

    Place GBC_panel_material.png in the ReShade texture search path.
*/

#include "ReShade.fxh"

uniform int FrameCount < source = "framecount"; >;

// -----------------------------------------------------------------------------
// Logical source and viewport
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
    ui_min = 1.80;
    ui_max = 2.60;
    ui_step = 0.01;
    ui_category = "Source";
    ui_label = "Input gamma";
> = 2.20;

uniform float OutputGamma <
    ui_type = "slider";
    ui_min = 1.80;
    ui_max = 2.60;
    ui_step = 0.01;
    ui_category = "Source";
    ui_label = "Output gamma";
> = 2.20;

// -----------------------------------------------------------------------------
// Locked Authentic geometry
// -----------------------------------------------------------------------------

uniform float GeometryBrightness <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 1.00;
    ui_step = 0.05;
    ui_category = "Authentic geometry";
    ui_label = "Add brightness";
    ui_tooltip = "Locked comparison baseline: 0.60.";
> = 0.60;

uniform bool BGRLayout <
    ui_category = "Authentic geometry";
    ui_label = "BGR layout";
> = false;

uniform float AntiBandingSmoothing <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 1.00;
    ui_step = 0.05;
    ui_category = "Authentic geometry";
    ui_label = "Anti-banding smoothing";
    ui_tooltip = "Locked comparison baseline: 0.30.";
> = 0.30;

uniform float OutputExposure <
    ui_type = "slider";
    ui_min = 0.50;
    ui_max = 1.50;
    ui_step = 0.01;
    ui_category = "Authentic geometry";
    ui_label = "Output exposure";
> = 1.00;

// -----------------------------------------------------------------------------
// Independent processing stages
// -----------------------------------------------------------------------------

uniform bool ApplyColourCorrection <
    ui_category = "Processing stages";
    ui_label = "Apply accurate colour correction";
    ui_tooltip = "Applies Gambatte Accurate GBC colour correction before any optional LCD matrix rendering.";
> = true;

uniform bool ApplyLCDMatrix <
    ui_category = "Processing stages";
    ui_label = "Apply LCD matrix";
    ui_tooltip = "Renders the Authentic GBC RGB subpixel matrix. Disable for colour-correction-only output.";
> = true;

uniform bool ApplyPanelMaterial <
    ui_category = "Processing stages";
    ui_label = "Apply panel material";
    ui_tooltip = "Applies the accepted fixed panel-material field. Has no effect when LCD matrix is disabled.";
> = true;

// -----------------------------------------------------------------------------
// Perceptual matrix prominence
// -----------------------------------------------------------------------------

uniform bool ApplyMatrixProminenceCompensation <
    ui_category = "Processing stages";
    ui_label = "Apply matrix-prominence compensation";
    ui_tooltip = "Reduces the perceptual prominence of the enlarged RGB matrix without changing the verified physical geometry.";
> = true;

uniform float MatrixProminence <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 1.00;
    ui_step = 0.05;
    ui_category = "Matrix prominence";
    ui_label = "Matrix prominence";
    ui_tooltip = "1.00 is the exact Authentic GBC matrix. Lower values retain progressively less internal RGB/gap contrast.";
> = 0.14;

uniform float PerceptualTargetGain <
    ui_type = "slider";
    ui_min = 0.80;
    ui_max = 1.20;
    ui_step = 0.01;
    ui_category = "Matrix prominence";
    ui_label = "Perceptual target gain";
    ui_tooltip = "Fine brightness trim for the cell-coherent target. Leave at 1.00 for the first test.";
> = 1.20;

// -----------------------------------------------------------------------------
// Viewing-distance integration
// -----------------------------------------------------------------------------

uniform bool ApplyViewingDistanceIntegration <
    ui_category = "Processing stages";
    ui_label = "Apply viewing-distance integration";
    ui_tooltip = "Subtly integrates the enlarged RGB matrix for large-display viewing. Only affects the game viewport when the LCD matrix is enabled.";
> = false;

uniform float ViewingDistanceSigma <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 1.00;
    ui_step = 0.05;
    ui_category = "Viewing distance";
    ui_label = "Integration sigma";
    ui_units = "output px";
    ui_tooltip = "Gaussian sigma in modern-display output pixels. 0.50-0.75 is the expected useful range; 1.00 is diagnostic.";
> = 0.50;

// -----------------------------------------------------------------------------
// LCD ghosting / interframe blending
// -----------------------------------------------------------------------------

uniform bool ApplyLCDGhosting <
    ui_category = "Processing stages";
    ui_label = "Apply LCD ghosting";
    ui_tooltip = "Blends the current processed frame with the previous processed frame. This is a temporal stage.";
> = true;

uniform float LCDLatency <
    ui_type = "slider";
    ui_min = 0.000;
    ui_max = 0.800;
    ui_step = 0.005;
    ui_category = "LCD ghosting";
    ui_label = "LCD latency / interframe blend";
    ui_tooltip = "0.333 is the customary accurate target. Higher values increase visible trailing.";
> = 0.333;

// -----------------------------------------------------------------------------
// Accurate GBC colour correction
// -----------------------------------------------------------------------------

uniform float ColourCorrectionStrength <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 1.00;
    ui_step = 0.05;
    ui_category = "GBC colour correction";
    ui_label = "Accurate colour correction";
    ui_tooltip = "Correction blend strength when the colour-correction stage is enabled.";
> = 1.00;

uniform float FrontlightPosition <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 1.00;
    ui_step = 0.05;
    ui_category = "GBC colour correction";
    ui_label = "Frontlight position";
    ui_tooltip = "Gambatte model: 0 = below screen, 0.50 = central, 1 = above screen.";
> = 0.50;

// -----------------------------------------------------------------------------
// Panel material isolation
// -----------------------------------------------------------------------------

uniform float PanelMaterialStrength <
    ui_type = "slider";
    ui_min = 0.00;
    ui_max = 4.00;
    ui_step = 0.05;
    ui_category = "Panel material";
    ui_label = "Panel material strength";
    ui_tooltip = "Multiplicative linear-light modulation. Zero exactly restores the Authentic GBC baseline.";
> = 4.00;

uniform float PanelMaterialBaseAmplitude <
    ui_type = "slider";
    ui_min = 0.005;
    ui_max = 0.060;
    ui_step = 0.001;
    ui_category = "Panel material";
    ui_label = "Material base amplitude";
    ui_tooltip = "Diagnostic scaling of the texture field. Leave at 0.030 for the first test.";
> = 0.060;

uniform int DebugView <
    ui_type = "combo";
    ui_items = "Off\0Coverage only\0Corrected source\0Raw source\0Panel material\0Panel material exaggerated\0";
    ui_category = "Debug";
    ui_label = "Debug view";
> = 0;

// -----------------------------------------------------------------------------
// External panel texture
// -----------------------------------------------------------------------------

texture2D GBCPanelMaterial <
    source = "GBC_panel_material.png";
>
{
    Width = 1024;
    Height = 1024;
    Format = RGBA8;
};

sampler2D SamplerGBCPanelMaterial
{
    Texture = GBCPanelMaterial;
    AddressU = CLAMP;
    AddressV = CLAMP;
    MagFilter = LINEAR;
    MinFilter = LINEAR;
    MipFilter = LINEAR;
};

texture2D GBCIntegrationHorizontalRT
{
    Width = BUFFER_WIDTH;
    Height = BUFFER_HEIGHT;
    Format = RGBA8;
};

texture2D GBCIntegratedFrameRT
{
    Width = BUFFER_WIDTH;
    Height = BUFFER_HEIGHT;
    Format = RGBA8;
};

sampler2D SamplerGBCIntegrationHorizontal
{
    Texture = GBCIntegrationHorizontalRT;
    AddressU = CLAMP;
    AddressV = CLAMP;
    MagFilter = POINT;
    MinFilter = POINT;
    MipFilter = POINT;
};

sampler2D SamplerGBCIntegratedFrame
{
    Texture = GBCIntegratedFrameRT;
    AddressU = CLAMP;
    AddressV = CLAMP;
    MagFilter = POINT;
    MinFilter = POINT;
    MipFilter = POINT;
};

texture2D GBCPerceptualFrameRT
{
    Width = BUFFER_WIDTH;
    Height = BUFFER_HEIGHT;
    Format = RGBA8;
};

sampler2D SamplerGBCPerceptualFrame
{
    Texture = GBCPerceptualFrameRT;
    AddressU = CLAMP;
    AddressV = CLAMP;
    MagFilter = POINT;
    MinFilter = POINT;
    MipFilter = POINT;
};

texture2D GBCCurrentFrameRT
{
    Width = BUFFER_WIDTH;
    Height = BUFFER_HEIGHT;
    Format = RGBA8;
};

texture2D GBCPreviousFrameRT
{
    Width = BUFFER_WIDTH;
    Height = BUFFER_HEIGHT;
    Format = RGBA8;
};

sampler2D SamplerGBCCurrentFrame
{
    Texture = GBCCurrentFrameRT;
    AddressU = CLAMP;
    AddressV = CLAMP;
    MagFilter = POINT;
    MinFilter = POINT;
    MipFilter = POINT;
};

sampler2D SamplerGBCPreviousFrame
{
    Texture = GBCPreviousFrameRT;
    AddressU = CLAMP;
    AddressV = CLAMP;
    MagFilter = POINT;
    MinFilter = POINT;
    MipFilter = POINT;
};

static const float EPSILON = 1e-6;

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

bool InsideViewport(float2 uv)
{
    const float2 size = GetViewportSize();
    const float2 origin = (1.0 - size) * 0.5;
    return uv.x >= origin.x && uv.y >= origin.y &&
           uv.x < origin.x + size.x && uv.y < origin.y + size.y;
}

float2 GetScaleInOutputPixels()
{
    const float2 viewportSize = GetViewportSize();
    return float2(viewportSize.x * BUFFER_WIDTH / SourceWidth,
                  viewportSize.y * BUFFER_HEIGHT / SourceHeight);
}

float2 SourceIndexToScreenUV(float2 sourceIndex)
{
    const float2 viewportSize = GetViewportSize();
    const float2 viewportOrigin = (1.0 - viewportSize) * 0.5;
    float2 sourceUV = (sourceIndex + 0.5) / float2(SourceWidth, SourceHeight);
    return viewportOrigin + sourceUV * viewportSize;
}

float Expand5ToSRGB(float value5)
{
    // Exact 5-bit replication: (x << 3) | (x >> 2)
    return (value5 * 8.0 + floor(value5 / 4.0)) / 255.0;
}

float Expand5GreenThroughRGB565(float value5)
{
    // Gambatte's RGB565 output stores 5-bit GBC green in the upper five bits
    // of the host 6-bit green channel, leaving the least-significant bit zero.
    // Expanded to 8-bit this is: (2*x << 2) | ((2*x) >> 4).
    return (value5 * 8.0 + floor(value5 / 8.0)) / 255.0;
}

float3 QuantiseRawGBC5(float3 srgb)
{
    return floor(saturate(srgb) * 31.0 + 0.5);
}

float3 ExpandNativeRawGBCColour(float3 rawSRGB)
{
    float3 rgb5 = QuantiseRawGBC5(rawSRGB);

    return float3(
        Expand5ToSRGB(rgb5.r),
        Expand5GreenThroughRGB565(rgb5.g),
        Expand5ToSRGB(rgb5.b)
    );
}

float3 ApplyAccurateGBCColourCorrection(float3 rawSRGB)
{
    float3 rgb5 = QuantiseRawGBC5(rawSRGB);
    float adjustedGamma = 2.2 - FrontlightPosition;
    float3 expanded = pow(rgb5 / 31.0, adjustedGamma);

    float3 corrected;
    corrected.r = 0.94 * (
        0.820 * expanded.r +
        0.240 * expanded.g -
        0.060 * expanded.b
    );
    corrected.g = 0.94 * (
        0.125 * expanded.r +
        0.665 * expanded.g +
        0.210 * expanded.b
    );
    corrected.b = 0.94 * (
        0.195 * expanded.r +
        0.075 * expanded.g +
        0.730 * expanded.b
    );

    corrected = pow(max(corrected, 0.0), 1.0 / 2.2);
    corrected = saturate(corrected);

    // Gambatte corrects palette entries at native 5-bit precision.
    float3 corrected5 = floor(corrected * 31.0 + 0.5);

    return float3(
        Expand5ToSRGB(corrected5.r),
        Expand5GreenThroughRGB565(corrected5.g),
        Expand5ToSRGB(corrected5.b)
    );
}

float3 SampleLogicalSourceSRGB(float2 sourceIndex)
{
    sourceIndex = clamp(sourceIndex,
                        float2(0.0, 0.0),
                        float2(SourceWidth - 1.0, SourceHeight - 1.0));

    float3 rawSRGB = tex2D(
        ReShade::BackBuffer,
        SourceIndexToScreenUV(sourceIndex)
    ).rgb;

    if (!ApplyColourCorrection)
    {
        // Preserve completely untouched Cowabunga output only when every
        // display-processing stage is bypassed. The LCD-matrix path uses
        // native GBC 5-bit palette precision.
        if (!ApplyLCDMatrix)
            return saturate(rawSRGB);

        return ExpandNativeRawGBCColour(rawSRGB);
    }

    float3 correctedSRGB = ApplyAccurateGBCColourCorrection(rawSRGB);

    return saturate(lerp(
        rawSRGB,
        correctedSRGB,
        ColourCorrectionStrength
    ));
}

float3 SampleLogicalSource(float2 sourceIndex)
{
    return pow(
        SampleLogicalSourceSRGB(sourceIndex),
        InputGamma
    );
}

float IntersectBlurredRectArea(float4 pixelSquare, float4 rect, float blur)
{
    float2 range2 = rect.zw - rect.xy;
    float4 range4 = float4(range2, range2);
    float4 rectOrigin = float4(rect.xy, rect.xy);
    float4 linearPart = clamp(pixelSquare - rectOrigin,
                              float4(0.0, 0.0, 0.0, 0.0),
                              range4);

    if (blur < 1.0e-6)
        return (linearPart.z - linearPart.x) *
               (linearPart.w - linearPart.y);

    float2 center2 = 0.5 * (rect.xy + rect.zw);
    float4 center4 = float4(center2, center2);
    float4 distanceToCenter = abs(pixelSquare - center4);
    float4 blur4 = float4(blur, blur, blur, blur);

    float4 xN = max(0.5 * (max(range4, blur4) + blur4) - distanceToCenter,
                    float4(0.0, 0.0, 0.0, 0.0)) / blur4;

    const float3 c = float3(-0.3635, 0.7270, 0.1365);
    float4 poly = (((c.x * xN + c.y) * xN + c.z) * xN * xN) *
                  min(range4, blur4);

    float4 transition = lerp(poly, range4 - poly, step(center4, pixelSquare));
    float4 result = lerp(linearPart,
                         transition,
                         step(0.5 * (range4 - blur4), distanceToCenter));

    return (result.z - result.x) * (result.w - result.y);
}

float SubpixelCoverage(float2 pixelCentre,
                       float2 shapeOrigin,
                       float2 subpixelSize,
                       float2 notchSize,
                       float effectiveBlur)
{
    float4 pixelSquare = float4(pixelCentre - 0.5,
                                pixelCentre + 0.5);
    float4 rect1 = float4(shapeOrigin,
                          shapeOrigin + float2(subpixelSize.x,
                                               subpixelSize.y - notchSize.y));
    float4 rect2 = float4(shapeOrigin + float2(notchSize.x,
                                               subpixelSize.y - notchSize.y),
                          shapeOrigin + subpixelSize);
    return IntersectBlurredRectArea(pixelSquare, rect1, effectiveBlur) +
           IntersectBlurredRectArea(pixelSquare, rect2, effectiveBlur);
}

float3 CoverageForSourcePixel(float2 pixelCentreRelativeToSource,
                              float2 scalePx)
{
    float effectiveBlur = AntiBandingSmoothing * min(scalePx.x, scalePx.y) * 0.5;
    const float2 baseSubpixelRatio = float2(0.296, 0.910);
    const float2 brightSubpixelRatio = float2(0.750, 0.930);
    const float2 baseNotchRatio = float2(0.115, 0.166);
    const float2 brightNotchRatio = float2(0.290, 0.170);

    float2 subpixelSize = scalePx * lerp(baseSubpixelRatio,
                                         brightSubpixelRatio,
                                         GeometryBrightness);
    float2 notchSize = scalePx * lerp(baseNotchRatio,
                                      brightNotchRatio,
                                      GeometryBrightness);
    float2 baseOrigin = (scalePx - subpixelSize) * 0.5;

    float3 coverage;
    coverage.r = SubpixelCoverage(pixelCentreRelativeToSource,
                                  baseOrigin + float2(-scalePx.x / 3.0, 0.0),
                                  subpixelSize, notchSize, effectiveBlur);
    coverage.g = SubpixelCoverage(pixelCentreRelativeToSource,
                                  baseOrigin,
                                  subpixelSize, notchSize, effectiveBlur);
    coverage.b = SubpixelCoverage(pixelCentreRelativeToSource,
                                  baseOrigin + float2(scalePx.x / 3.0, 0.0),
                                  subpixelSize, notchSize, effectiveBlur);

    return BGRLayout ? coverage.bgr : coverage;
}

float SamplePanelMaterial(float2 contentUV)
{
    float3 tex = tex2D(SamplerGBCPanelMaterial, contentUV).rgb;
    return dot(tex, float3(0.3333333, 0.3333333, 0.3333333)) * 2.0 - 1.0;
}

float4 PS_RenderCurrentPipeline(float4 position : SV_Position,
                                float2 texcoord : TEXCOORD) : SV_Target
{
    if (!InsideViewport(texcoord))
        return tex2D(ReShade::BackBuffer, texcoord);

    const float2 viewportSize = GetViewportSize();
    const float2 viewportOrigin = (1.0 - viewportSize) * 0.5;
    const float2 contentUV = (texcoord - viewportOrigin) / viewportSize;
    const float2 sourceCoord = contentUV * float2(SourceWidth, SourceHeight);
    const float2 sourceBase = floor(sourceCoord);
    const float2 fracCoord = sourceCoord - sourceBase;
    const float2 scalePx = GetScaleInOutputPixels();

    // Flat-output path. Colour correction remains independently available.
    if (!ApplyLCDMatrix)
    {
        float3 flatSRGB = SampleLogicalSourceSRGB(sourceBase);

        if (DebugView == 3)
        {
            float3 raw = tex2D(
                ReShade::BackBuffer,
                SourceIndexToScreenUV(sourceBase)
            ).rgb;
            return float4(raw, 1.0);
        }

        return float4(flatSRGB, 1.0);
    }

    float3 linearResult = float3(0.0, 0.0, 0.0);
    float3 coverageResult = float3(0.0, 0.0, 0.0);

    float2 neighbourDirection = step(float2(0.5, 0.5), fracCoord) * 2.0 - 1.0;
    float2 offsets[4] = {
        float2(0.0, 0.0),
        float2(neighbourDirection.x, 0.0),
        float2(0.0, neighbourDirection.y),
        neighbourDirection
    };

    [unroll]
    for (int i = 0; i < 4; ++i)
    {
        float2 sampleIndex = sourceBase + offsets[i];
        float2 pixelCentreRelative = (fracCoord - offsets[i]) * scalePx;
        float3 coverage = CoverageForSourcePixel(pixelCentreRelative, scalePx);
        float3 sourceLinear = SampleLogicalSource(sampleIndex);
        linearResult += sourceLinear * coverage;
        coverageResult += coverage;
    }

    linearResult *= OutputExposure;

    float material = SamplePanelMaterial(contentUV);

    if (ApplyPanelMaterial)
    {
        float materialGain = max(
            0.0,
            1.0 +
            material *
            PanelMaterialBaseAmplitude *
            PanelMaterialStrength
        );
        linearResult *= materialGain;
    }

    float3 finalRGB = pow(saturate(linearResult),
                          1.0 / max(OutputGamma, EPSILON));

    if (DebugView == 1)
        return float4(saturate(coverageResult), 1.0);
    if (DebugView == 2)
    {
        float3 src = SampleLogicalSourceSRGB(sourceBase);
        return float4(src, 1.0);
    }
    if (DebugView == 3)
    {
        float3 raw = tex2D(ReShade::BackBuffer,
                           SourceIndexToScreenUV(sourceBase)).rgb;
        return float4(raw, 1.0);
    }
    if (DebugView == 4)
    {
        float v = material * 0.5 + 0.5;
        return float4(v, v, v, 1.0);
    }
    if (DebugView == 5)
    {
        float v = saturate(material * 2.5 * 0.5 + 0.5);
        return float4(v, v, v, 1.0);
    }

    return float4(finalRGB, 1.0);
}


float2 ClampToGameViewport(float2 uv)
{
    float2 viewportSize = GetViewportSize();
    float2 viewportOrigin = (1.0 - viewportSize) * 0.5;
    float2 halfTexel = float2(
        0.5 * BUFFER_RCP_WIDTH,
        0.5 * BUFFER_RCP_HEIGHT
    );

    return clamp(
        uv,
        viewportOrigin + halfTexel,
        viewportOrigin + viewportSize - halfTexel
    );
}

void GetViewingDistanceWeights(
    float sigma,
    out float centreWeight,
    out float firstWeight,
    out float secondWeight
)
{
    float safeSigma = max(sigma, 0.001);
    float invTwoSigmaSquared = 0.5 / (
        safeSigma * safeSigma
    );

    float w0 = 1.0;
    float w1 = exp(-1.0 * invTwoSigmaSquared);
    float w2 = exp(-4.0 * invTwoSigmaSquared);
    float normalizer = w0 + 2.0 * (w1 + w2);

    centreWeight = w0 / normalizer;
    firstWeight = w1 / normalizer;
    secondWeight = w2 / normalizer;
}

float3 DecodeIntegrationSample(float3 srgb)
{
    return pow(
        saturate(srgb),
        OutputGamma
    );
}

float3 EncodeIntegrationSample(float3 linearRGB)
{
    return pow(
        saturate(linearRGB),
        1.0 / max(OutputGamma, EPSILON)
    );
}

float4 PS_IntegrateHorizontal(
    float4 position : SV_Position,
    float2 texcoord : TEXCOORD
) : SV_Target
{
    float4 current = tex2D(
        SamplerGBCCurrentFrame,
        texcoord
    );

    if (
        !ApplyViewingDistanceIntegration ||
        !ApplyLCDMatrix ||
        ViewingDistanceSigma <= 0.001 ||
        DebugView != 0 ||
        !InsideViewport(texcoord)
    )
        return current;

    float centreWeight;
    float firstWeight;
    float secondWeight;

    GetViewingDistanceWeights(
        ViewingDistanceSigma,
        centreWeight,
        firstWeight,
        secondWeight
    );

    float2 onePixel = float2(
        BUFFER_RCP_WIDTH,
        0.0
    );

    float2 uvM2 = ClampToGameViewport(
        texcoord - 2.0 * onePixel
    );
    float2 uvM1 = ClampToGameViewport(
        texcoord - onePixel
    );
    float2 uvP1 = ClampToGameViewport(
        texcoord + onePixel
    );
    float2 uvP2 = ClampToGameViewport(
        texcoord + 2.0 * onePixel
    );

    float3 integrated =
        DecodeIntegrationSample(current.rgb) *
        centreWeight;

    integrated += (
        DecodeIntegrationSample(
            tex2D(
                SamplerGBCCurrentFrame,
                uvM1
            ).rgb
        ) +
        DecodeIntegrationSample(
            tex2D(
                SamplerGBCCurrentFrame,
                uvP1
            ).rgb
        )
    ) * firstWeight;

    integrated += (
        DecodeIntegrationSample(
            tex2D(
                SamplerGBCCurrentFrame,
                uvM2
            ).rgb
        ) +
        DecodeIntegrationSample(
            tex2D(
                SamplerGBCCurrentFrame,
                uvP2
            ).rgb
        )
    ) * secondWeight;

    return float4(
        EncodeIntegrationSample(integrated),
        current.a
    );
}

float4 PS_IntegrateVertical(
    float4 position : SV_Position,
    float2 texcoord : TEXCOORD
) : SV_Target
{
    float4 horizontal = tex2D(
        SamplerGBCIntegrationHorizontal,
        texcoord
    );

    if (
        !ApplyViewingDistanceIntegration ||
        !ApplyLCDMatrix ||
        ViewingDistanceSigma <= 0.001 ||
        DebugView != 0 ||
        !InsideViewport(texcoord)
    )
        return horizontal;

    float centreWeight;
    float firstWeight;
    float secondWeight;

    GetViewingDistanceWeights(
        ViewingDistanceSigma,
        centreWeight,
        firstWeight,
        secondWeight
    );

    float2 onePixel = float2(
        0.0,
        BUFFER_RCP_HEIGHT
    );

    float2 uvM2 = ClampToGameViewport(
        texcoord - 2.0 * onePixel
    );
    float2 uvM1 = ClampToGameViewport(
        texcoord - onePixel
    );
    float2 uvP1 = ClampToGameViewport(
        texcoord + onePixel
    );
    float2 uvP2 = ClampToGameViewport(
        texcoord + 2.0 * onePixel
    );

    float3 integrated =
        DecodeIntegrationSample(horizontal.rgb) *
        centreWeight;

    integrated += (
        DecodeIntegrationSample(
            tex2D(
                SamplerGBCIntegrationHorizontal,
                uvM1
            ).rgb
        ) +
        DecodeIntegrationSample(
            tex2D(
                SamplerGBCIntegrationHorizontal,
                uvP1
            ).rgb
        )
    ) * firstWeight;

    integrated += (
        DecodeIntegrationSample(
            tex2D(
                SamplerGBCIntegrationHorizontal,
                uvM2
            ).rgb
        ) +
        DecodeIntegrationSample(
            tex2D(
                SamplerGBCIntegrationHorizontal,
                uvP2
            ).rgb
        )
    ) * secondWeight;

    return float4(
        EncodeIntegrationSample(integrated),
        horizontal.a
    );
}


float GetAuthenticSubpixelFillArea()
{
    const float2 baseSubpixelRatio = float2(
        0.296,
        0.910
    );
    const float2 brightSubpixelRatio = float2(
        0.750,
        0.930
    );
    const float2 baseNotchRatio = float2(
        0.115,
        0.166
    );
    const float2 brightNotchRatio = float2(
        0.290,
        0.170
    );

    float2 subpixelRatio = lerp(
        baseSubpixelRatio,
        brightSubpixelRatio,
        GeometryBrightness
    );
    float2 notchRatio = lerp(
        baseNotchRatio,
        brightNotchRatio,
        GeometryBrightness
    );

    return saturate(
        subpixelRatio.x *
        subpixelRatio.y -
        notchRatio.x *
        notchRatio.y
    );
}

float3 GetPerceptualCellTarget(
    float2 contentUV
)
{
    float2 sourceCoord = contentUV * float2(
        SourceWidth,
        SourceHeight
    );
    float2 sourceBase = floor(sourceCoord);

    float3 logicalSRGB = SampleLogicalSourceSRGB(
        sourceBase
    );

    float targetLevel = GetAuthenticSubpixelFillArea();
    float exposureInSRGB = pow(
        max(OutputExposure, 0.0),
        1.0 / max(OutputGamma, EPSILON)
    );

    float materialGain = 1.0;

    if (ApplyPanelMaterial)
    {
        float material = SamplePanelMaterial(
            contentUV
        );

        float linearMaterialGain = max(
            0.0,
            1.0 +
            material *
            PanelMaterialBaseAmplitude *
            PanelMaterialStrength
        );

        materialGain = pow(
            linearMaterialGain,
            1.0 / max(OutputGamma, EPSILON)
        );
    }

    return saturate(
        logicalSRGB *
        targetLevel *
        exposureInSRGB *
        materialGain *
        PerceptualTargetGain
    );
}

float4 PS_ApplyMatrixProminence(
    float4 position : SV_Position,
    float2 texcoord : TEXCOORD
) : SV_Target
{
    float4 matrixFrame = tex2D(
        SamplerGBCIntegratedFrame,
        texcoord
    );

    if (
        !ApplyMatrixProminenceCompensation ||
        !ApplyLCDMatrix ||
        MatrixProminence >= 0.999 ||
        DebugView != 0 ||
        !InsideViewport(texcoord)
    )
        return matrixFrame;

    float2 viewportSize = GetViewportSize();
    float2 viewportOrigin = (
        1.0 -
        viewportSize
    ) * 0.5;

    float2 contentUV = (
        texcoord -
        viewportOrigin
    ) / viewportSize;

    float3 perceptualTarget = GetPerceptualCellTarget(
        contentUV
    );

    float3 result = lerp(
        perceptualTarget,
        matrixFrame.rgb,
        saturate(MatrixProminence)
    );

    return float4(
        saturate(result),
        matrixFrame.a
    );
}


float4 PS_PresentGhosted(float4 position : SV_Position,
                         float2 texcoord : TEXCOORD) : SV_Target
{
    float4 currentFrame = tex2D(SamplerGBCPerceptualFrame, texcoord);

    // Do not temporally blend debug views.
    if (DebugView != 0)
        return currentFrame;

    if (!ApplyLCDGhosting || FrameCount <= 0)
        return currentFrame;

    if (!InsideViewport(texcoord))
        return currentFrame;

    float4 previousFrame = tex2D(SamplerGBCPreviousFrame, texcoord);
    float blendAmount = saturate(LCDLatency);

    return lerp(currentFrame, previousFrame, blendAmount);
}

float4 PS_CopyCurrentToHistory(float4 position : SV_Position,
                               float2 texcoord : TEXCOORD) : SV_Target
{
    return tex2D(SamplerGBCPerceptualFrame, texcoord);
}

technique GBC_Reflective_LCD_Accuracy
{
    pass RenderCurrentPipeline
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_RenderCurrentPipeline;
        RenderTarget = GBCCurrentFrameRT;
    }

    pass IntegrateHorizontal
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_IntegrateHorizontal;
        RenderTarget = GBCIntegrationHorizontalRT;
    }

    pass IntegrateVertical
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_IntegrateVertical;
        RenderTarget = GBCIntegratedFrameRT;
    }

    pass ApplyMatrixProminence
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_ApplyMatrixProminence;
        RenderTarget = GBCPerceptualFrameRT;
    }

    pass PresentGhosted
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_PresentGhosted;
    }

    pass UpdateHistory
    {
        VertexShader = PostProcessVS;
        PixelShader = PS_CopyCurrentToHistory;
        RenderTarget = GBCPreviousFrameRT;
    }
}
