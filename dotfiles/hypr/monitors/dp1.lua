-- Primary Gaming/VR display (enabled in Gaming/VR Mode, disabled in Mining Mode)
return {
    output            = "DP-1",
    mode              = "3840x2160@240",
    position          = "auto",
    scale             = 1.5,
    bitdepth          = 10,
    vrr               = 1,
    cm                = "srgb",
    sdr_eotf          = "gamma24",
    sdr_min_luminance = 0,
    sdrbrightness     = 0.01,
    sdr_max_luminance = 400,
}
