/*
    Cowabunga Collection console viewport guard, v1.1

    Required order:
      1. CowabungaViewport_Top
      2. CRT_Guest_NTSC
      3. CRT_Royale
      4. CowabungaViewport_Bottom

    The top technique saves the untouched frame and replaces everything
    outside Cowabunga's centred, full-height 4:3 gameplay viewport with black.
    Guest-NTSC and CRT-Royale then process only the intended presentation
    region. The bottom technique restores the original bezel artwork.

    Viewports:
      1920x1080  -> x = 240..1679
      2560x1440  -> x = 320..2239
      3840x2160  -> x = 480..3359
      4096x2160  -> x = 608..3487

    v1.1:
      - Moves viewport arithmetic into a function because ReShade FX does not
        permit function calls in global constant initialisers.
      - Removes the namespace so preset technique names resolve directly.
*/

#include "ReShade.fxh"

texture CBG_OriginalFrame
{
    Width = BUFFER_WIDTH;
    Height = BUFFER_HEIGHT;
};

sampler CBG_OriginalSampler
{
    Texture = CBG_OriginalFrame;
};

bool CBG_InsideGameplay(float2 pixel_position)
{
    // Every supported height is divisible by three, so the centred 4:3 width
    // is integral without an explicit rounding operation.
    float viewport_width = BUFFER_HEIGHT * (4.0 / 3.0);
    float viewport_left = (BUFFER_WIDTH - viewport_width) * 0.5;

    return
        pixel_position.x >= viewport_left &&
        pixel_position.x < viewport_left + viewport_width &&
        pixel_position.y >= 0.0 &&
        pixel_position.y < BUFFER_HEIGHT;
}

float4 CBG_BackupPS(
    float4 position : SV_Position,
    float2 texcoord : TEXCOORD
) : SV_Target
{
    return tex2D(ReShade::BackBuffer, texcoord);
}

float4 CBG_PreparePS(
    float4 position : SV_Position,
    float2 texcoord : TEXCOORD
) : SV_Target
{
    if (CBG_InsideGameplay(position.xy))
        return tex2D(ReShade::BackBuffer, texcoord);

    return float4(0.0, 0.0, 0.0, 1.0);
}

float4 CBG_RestorePS(
    float4 position : SV_Position,
    float2 texcoord : TEXCOORD
) : SV_Target
{
    if (CBG_InsideGameplay(position.xy))
        return tex2D(ReShade::BackBuffer, texcoord);

    return tex2D(CBG_OriginalSampler, texcoord);
}

technique CowabungaViewport_Top
<
    ui_tooltip =
        "Place immediately above CRT_Guest_NTSC. Saves the untouched frame "
        "and supplies black side areas to the CRT chain.";
>
{
    pass BackupOriginal
    {
        VertexShader = PostProcessVS;
        PixelShader = CBG_BackupPS;
        RenderTarget = CBG_OriginalFrame;
    }

    pass PrepareGameplay
    {
        VertexShader = PostProcessVS;
        PixelShader = CBG_PreparePS;
    }
}

technique CowabungaViewport_Bottom
<
    ui_tooltip =
        "Place immediately below CRT_Royale. Restores Cowabunga's untouched "
        "bezels outside the gameplay viewport.";
>
{
    pass RestoreBezels
    {
        VertexShader = PostProcessVS;
        PixelShader = CBG_RestorePS;
    }
}
