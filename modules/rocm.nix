{ config, lib, pkgs, ... }:

{
  # Mesa Vulkan/OpenGL + 32-bit support and ROCm CLR runtime
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      rocmPackages.clr
    ];
  };

  # Native ROCm OpenCL ICD registration
  hardware.amdgpu.opencl.enable = true;

  # Expose HIP libraries at /opt/rocm/hip for tools that hardcode that path
  systemd.tmpfiles.rules = [
    "L+    /opt/rocm/hip   -    -    -     -    ${pkgs.rocmPackages.clr}"
  ];

  # Multi-GPU ROCm stability (iommu=pt) and iGPU scanout workarounds
  boot.kernelParams = [
    "amd_iommu=on"
    "iommu=pt"
    "amdgpu.sg_display=0"
    "amdgpu.dcdebugmask=0x412"
  ];

  # ROCm compute diagnostics and GPU monitoring
  environment.systemPackages = with pkgs; [
    clinfo
    rocmPackages.rocminfo
    rocmPackages.rocm-smi
    amdgpu_top
    radeontop
  ];
}
